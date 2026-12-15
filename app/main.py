# -*- coding: utf-8 -*-

import os
import logging
from contextlib import asynccontextmanager
import anyio
from fastapi import FastAPI, Request
from saxonche import PySaxonProcessor
from fastapi.responses import HTMLResponse, JSONResponse
from fastapi.concurrency import run_in_threadpool
from fastapi.staticfiles import StaticFiles
from app.utils import find_test, xslt_to_string, get_test_metadata, get_time_state, get_score, store_mcq_scores, je_odhalene, otazky_s_napovedou, nazov_kapitoly
from app.routers.ai import OLLAMA_RUNNER_OPTIONS, _spocitaj_napovedy_testu, pocet_otazok_s_napovedou
from fastapi.exceptions import HTTPException
from fastapi.templating import Jinja2Templates
from fastapi.middleware.trustedhost import TrustedHostMiddleware
from app.mytypes import BoolQuery, StringPath, StringQuery, Proc, Logger, KlucCache, McqHotove, XsltPools, Templates, User
from app.routers import tests
from app.routers import testrun
from app.routers import results
from app.routers import downloads
from app.routers import questions
from app.routers import ai
from app.routers import ainapovedy
from app.routers import importanswers
from app.routers import aievaluate
from app.routers import relacie
from app.routers.aiproviders import get_provider
from app.permissions import readonly_blokuje


async def custom_http_exception_handler(request: Request, _: HTTPException):
   return app.state.templates.TemplateResponse(request, 'error404_pisomky.html', status_code=404)

exceptions = {404: custom_http_exception_handler}

#najdlhsie cakanie na ohrev modelu pri starte (s); bez limitu by Ollama, ktora neodpoveda, zablokovala start workera
OLLAMA_OHREV_TIMEOUT = 30

@asynccontextmanager
async def lifespan(app: FastAPI):
   try:
      import ollama
      with anyio.fail_after(OLLAMA_OHREV_TIMEOUT):
         await ollama.AsyncClient().chat(
            model=os.getenv('OLLAMA_MODEL', 'qwen3.5:9b'),
            messages=[{'role': 'user', 'content': ''}],
            think=False,
            options={**OLLAMA_RUNNER_OPTIONS, 'num_predict': 1}
         )
   except Exception as e:
      logging.getLogger('pisomky').warning(f'ohrev Ollamy zlyhal, aplikacia startuje bez neho: {e!r}')
   async with anyio.create_task_group() as tg:
      app.state.task_group = tg
      yield
   app.state.proc.close()

# telemetry logs vypnute: FastAPI 0.165.1 vola opentelemetry get_logger() pozicne, co od opentelemetry-api 1.46
# konci TypeError pri kazdej poziadavke
app = FastAPI(lifespan=lifespan, exception_handlers=exceptions, docs_url=None, redoc_url=None, openapi_url=None,  # type: ignore[arg-type]
   telemetry={'logs': False})

#globalny Saxon procesor aby sa nemusel vytvarat niekolkokrat
app.state.proc = PySaxonProcessor(license=False)

#globalne Jinja2Templates
app.state.templates = Jinja2Templates(directory='./app/templates')

#cache pre rychle vyhladavanie testov podla kluca
app.state.kluc_cache = {}

#cache pre rychle vyhladavanie otazok podla id
app.state.otazka_cache = {}

#cache pre rychle vyhladavanie kategorii podla id
app.state.kategoria_cache = {}

#kluc testu -> podpis suboru odpovedi po zapise MCQ bodov (store_mcq_scores), aby sa nespracuvalo zbytocne znova
app.state.mcq_hotove = {}

#cache pre rychle vyhladavanie kapitol podla id
app.state.kapitola_cache = {}

#pool skompilovaných XSLT šablón (stylesheet_file -> Queue[XsltExecutable])
app.state.xslt_pools = {}

#cache pre .perm subor (opravnenia ucitelov), hot-reload podla mtime
app.state.perm_cache = {}

#AI provider pre import skenovanych odpovedi
app.state.ai_provider = get_provider()

logging.basicConfig(level=logging.INFO)
#hypercorn.error ma vlastny handler, ktory si Hypercorn nastavuje (aj propagate) az po nacitani appky;
#filter na root handleri zabrani, aby sa jeho spravy vypisovali este raz cez basicConfig
for _handler in logging.getLogger().handlers:
   _handler.addFilter(lambda zaznam: zaznam.name != "hypercorn.error")
app.state.logger = logging.getLogger("pisomky")

#spracovanie poziadaviek, len ak maju spravne nastavenu hlavicku Host
app.add_middleware(TrustedHostMiddleware, allowed_hosts=[os.getenv('ALLOWED_HOST', 'pisomky.ternac.net')])

#ucty s opravnenim 'readonly' (.perm) smu na /admin* len citat, pozri permissions.readonly_blokuje
@app.middleware('http')
async def readonly_ucty(request: Request, call_next):
   if readonly_blokuje(request.app.state.perm_cache, request.headers.get('X-Remote-User'), request.method, request.url.path):
      return JSONResponse(status_code=403, content={'detail': 'Účet je iba na čítanie'})
   return await call_next(request)

#zakomponovanie ineho suboru
app.include_router(tests.router)
app.include_router(testrun.router)
app.include_router(results.router)
app.include_router(downloads.router)
app.include_router(questions.router)
app.include_router(ai.router)
app.include_router(ainapovedy.router)
app.include_router(importanswers.router)
app.include_router(aievaluate.router)
app.include_router(relacie.router)

#adresar so statickymi zdrojmi
app.mount('/pubres', StaticFiles(directory='./pubres'), name='pubres')


@app.get('/', response_class=HTMLResponse)
async def index(request: Request, templates: Templates):
   return templates.TemplateResponse(request, 'index.html')

@app.get('/admin', response_class=HTMLResponse)
async def admin(proc: Proc, logger: Logger, xslt_pools: XsltPools, user: User, predmet: StringQuery = ''):
   try:
      vysledok = xslt_to_string(proc, stylesheet_file='./res/xslt/overviewtests.xsl', params={'autor': user, 'predmet': predmet}, xslt_pools=xslt_pools)
      return HTMLResponse(content=vysledok, status_code=200)
   except Exception as e:
      logger.error(f'chyba admin: {e}')
      raise HTTPException(status_code=400, detail=str(e))

@app.get('/{kluc}', response_class=HTMLResponse)
async def view(request: Request, proc: Proc, logger: Logger, kluc_cache: KlucCache, mcq_hotove: McqHotove, xslt_pools: XsltPools, templates: Templates, kluc: StringPath, edit: BoolQuery = False):
   if not (kluc := kluc.strip()): #ked uzivatel zada kluc z prazdnych znakov
      return templates.TemplateResponse(request, 'index.html', {'detail': 'wrongKey'}, status_code=400)
   node = find_test(proc, kluc, True, cache=kluc_cache)
   if node is None: #ked nenajdem test prisluchajuci danemu klucu
      return templates.TemplateResponse(request, 'index.html', {'detail': 'missingTest'}, status_code=404)
   token: str | None = ''
   try:
      stav = get_time_state(node, node.get_parent())
      if stav == 'before':
         return templates.TemplateResponse(request, 'index.html', {'detail': 'beforeTime'})
      if stav == 'after':
         await run_in_threadpool(store_mcq_scores, kluc, kluc_cache, mcq_hotove)
         if je_odhalene(kluc, kluc_cache):
            vysledok = xslt_to_string(proc, stylesheet_file='./res/xslt/showresult_student.xsl', xdm_node=node, xslt_pools=xslt_pools)
            return HTMLResponse(content=vysledok, status_code=200)
         score = get_score(proc, kluc, kluc_cache)
         if score:
            predmet, _, _, kapitola, _ = get_test_metadata(proc, node)
            return templates.TemplateResponse(request, 'index.html', {'detail': 'scored', 'score': score, 'predmet': predmet, 'kapitola': nazov_kapitoly(predmet, kapitola)})
         return templates.TemplateResponse(request, 'index.html', {'detail': 'pending'})
      xp = proc.new_xpath_processor()
      xp.set_context(xdm_item=node)
      token = await run_in_threadpool(relacie.otvor, kluc)
      if token is None:  #test pisu na inom mieste; obsah testu sa nevracia
         return templates.TemplateResponse(request, 'index.html', {'detail': 'occupied'}, status_code=423)
      predmet, trieda, skupina, kapitola, fileid = get_test_metadata(proc, node)
      povolene = otazky_s_napovedou(predmet, kapitola)
      pocet_otazok = pocet_otazok_s_napovedou(xp, node, povolene)
      subor = f'./res/xml/feedback/{predmet}/{predmet}_{trieda}{skupina}_{kapitola}_{fileid}.xml'
      napovedy_zostatok = max(0, pocet_otazok - _spocitaj_napovedy_testu(subor, kluc))
      if edit:
         vysledok = xslt_to_string(proc, stylesheet_file='./res/xslt/writetest.xsl', xdm_node=node, params={'admin': False, 'napovedy_zostatok': napovedy_zostatok, 'napovedy_povolene': ' '.join(povolene), 'token': token}, xslt_pools=xslt_pools)
      else:
         vysledok = xslt_to_string(proc, stylesheet_file='./res/xslt/showtest.xsl', xdm_node=node, params={'admin': False, 'napovedy_zostatok': napovedy_zostatok, 'napovedy_povolene': ' '.join(povolene), 'token': token}, xslt_pools=xslt_pools)
      return HTMLResponse(content=vysledok, status_code=200)
   except Exception as e:
      #zaciatok citania chyby (cesty, Saxon) nema vidiet ziak; ucitel ma podrobnosti v logu
      logger.error(f'chyba view: {e}')
      if token:  #stranku sa nepodarilo vyrobit, ziak token nedostal, prenajom by ho zbytocne zdrzal
         await run_in_threadpool(relacie.uvolni, kluc, token)
      return templates.TemplateResponse(request, 'index.html', {'detail': 'error'}, status_code=500)

@app.get('/admin/{kluc}', response_class=HTMLResponse)
async def adminview(request: Request, proc: Proc, logger: Logger, kluc_cache: KlucCache, xslt_pools: XsltPools, templates: Templates, kluc: StringPath, edit: BoolQuery = False):
   node = find_test(proc, kluc, True, cache=kluc_cache)
   if node is None: #ked nenajdem test prisluchajuci danemu klucu
      return templates.TemplateResponse(request, 'index.html', {'detail': 'missingTest'}, status_code=404)
   try:
      xp = proc.new_xpath_processor()
      xp.set_context(xdm_item=node)
      predmet, trieda, skupina, kapitola, fileid = get_test_metadata(proc, node)
      povolene = otazky_s_napovedou(predmet, kapitola)
      pocet_otazok = pocet_otazok_s_napovedou(xp, node, povolene)
      subor = f'./res/xml/feedback/{predmet}/{predmet}_{trieda}{skupina}_{kapitola}_{fileid}.xml'
      napovedy_zostatok = max(0, pocet_otazok - _spocitaj_napovedy_testu(subor, kluc))
      token = relacie.vydaj_ucitelsky_token(kluc)  #ucitel prenajom nevyzaduje ani neblokuje
      if edit:
         vysledok = xslt_to_string(proc, stylesheet_file='./res/xslt/writetest.xsl', xdm_node=node, params={'admin': True, 'napovedy_zostatok': napovedy_zostatok, 'napovedy_povolene': ' '.join(povolene), 'token': token}, xslt_pools=xslt_pools)
      else:
         vysledok = xslt_to_string(proc, stylesheet_file='./res/xslt/showtest.xsl', xdm_node=node, params={'admin': True, 'napovedy_zostatok': napovedy_zostatok, 'napovedy_povolene': ' '.join(povolene), 'token': token}, xslt_pools=xslt_pools)
      return HTMLResponse(content=vysledok, status_code=200)
   except Exception as e:
      logger.error(f'chyba adminview: {e}')
      raise HTTPException(status_code=400, detail=str(e))
