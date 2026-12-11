# -*- coding: utf-8 -*-
"""
Informacna otazka (otvorena, body="0", napr. "Pracujte so serverom ..."): je to len zadanie, takze ziak nema pole
na odpoved, formular ucitela nema body ani komentar, skupinova statistika ju vynecha a test bez jej znamky nie je neuplny.
V hodnotiacom formulari (*_ka) je otvorena 0b otazka spatna vazba ziaka, tam pole ostava.
"""

import shutil
from pathlib import Path

import pytest
from saxonche import PySaxonProcessor

from app.utils import xquery_to_string, xslt_to_string

PROJECT_ROOT = Path(__file__).parent.parent
PREDMET = 'TSTINFO'
QUESTIONS_FILE = PROJECT_ROOT / 'res/xml/questions' / PREDMET / f'{PREDMET}_01.xml'
TESTY_DIR = PROJECT_ROOT / 'res/xml/tests' / PREDMET
ANSWERS_DIR = PROJECT_ROOT / 'res/xml/answers' / PREDMET
TEST_SUBOR = f'{PREDMET}_X_01_1234.xml'

QUESTIONS_XML = f"""<?xml version='1.1' encoding='UTF-8'?>
<kapitola predmet="{PREDMET}" id="01" nazov="Info">
   <kategoria pocet="1" static="1" body="0" id="kat0">
      <otazka static="1" body="0" id="info"><znenie>Pracujte so serverom</znenie></otazka>
   </kategoria>
   <kategoria pocet="1" static="1" id="kat1">
      <otazka static="1" body="10" id="uloha"><znenie>Uloha</znenie></otazka>
   </kategoria>
</kapitola>
"""

TESTY_XML = f"""<testy xml:lang="sk" predmet="{PREDMET}" trieda="X" skupina="" kapitola="01" fileid="1234" gendat="2026-01-01T00:00:00">
   <test id="k1">
      <otazka id="info" static="1" body="0"><znenie>Pracujte so serverom</znenie></otazka>
      <otazka id="uloha" static="1" body="10"><znenie>Uloha</znenie></otazka>
   </test>
</testy>
"""

ANSWERS_XML = """<odpovede>
   <test id="k1" dat="2026-01-02T10:00:00">
      <otazka id="uloha" body="7" koment="">hotovo</otazka>
   </test>
</odpovede>
"""


@pytest.fixture(scope='module')
def proc():
   with PySaxonProcessor(license=False) as p:
      yield p


@pytest.fixture(autouse=True)
def subory():
   for adresar in (QUESTIONS_FILE.parent, TESTY_DIR, ANSWERS_DIR):
      adresar.mkdir(parents=True, exist_ok=True)
   QUESTIONS_FILE.write_text(QUESTIONS_XML, encoding='utf-8')
   (TESTY_DIR / TEST_SUBOR).write_text(TESTY_XML, encoding='utf-8')
   (ANSWERS_DIR / TEST_SUBOR).write_text(ANSWERS_XML, encoding='utf-8')
   yield
   for adresar in (QUESTIONS_FILE.parent, TESTY_DIR, ANSWERS_DIR):
      shutil.rmtree(adresar, ignore_errors=True)


def _html(proc, stylesheet, params=None):
   node = proc.parse_xml(xml_file_name=str(TESTY_DIR / TEST_SUBOR))
   xp = proc.new_xpath_processor()
   xp.set_context(xdm_item=node)
   test = next(iter(xp.evaluate('/testy/test')))
   return xslt_to_string(proc, stylesheet_file=str(PROJECT_ROOT / 'res/xslt' / stylesheet), xdm_node=test, params=params)


def test_formular_ucitela_nema_body_ani_komentar_pre_informacnu_otazku(proc):
   html = _html(proc, 'showresult.xsl')
   assert 'name="h_uloha"' in html
   assert 'name="k_uloha"' in html
   assert 'name="h_info"' not in html
   assert 'name="k_info"' not in html
   assert 'id="uloha" name="uloha"' in html
   assert 'id="info" name="info"' not in html


def test_ziak_nema_pole_na_odpoved_pri_informacnej_otazke(proc):
   html = _html(proc, 'writetest.xsl', {'admin': False, 'napovedy_zostatok': 3, 'napovedy_povolene': ''})
   assert 'Pracujte so serverom' in html
   assert 'id="uloha" name="uloha"' in html
   assert 'id="info"' not in html
   assert html.count('class="flex-container-table-odpoved"') == 1


def test_hodnotiaci_formular_ma_pole_aj_pri_0b_otvorenej_otazke(proc):
   testy = TESTY_XML.replace('<otazka id="uloha" static="1" body="10"><znenie>Uloha</znenie></otazka>',
                             '<otazka id="hviezdy" rating="1" body="0"><znenie>Hodnotenie</znenie></otazka>')
   (TESTY_DIR / TEST_SUBOR).write_text(testy, encoding='utf-8')
   html = _html(proc, 'writetest.xsl', {'admin': False, 'napovedy_zostatok': 3, 'napovedy_povolene': ''})
   assert 'id="info" name="info"' in html


def test_test_bez_znamky_informacnej_otazky_je_ohodnoteny(proc):
   html = _html(proc, 'showresult_student.xsl')
   assert 'ešte nie sú ohodnotené' not in html
   assert 'Hodnotenie: 7/10' in html
   assert html.count('class="flex-container-table-odpoved"') == 1
   assert 'nehodnotené' not in html


def test_skupinova_statistika_vynecha_informacnu_otazku(proc):
   params = {'predmet': PREDMET, 'trieda': 'X', 'skupina': '', 'kapitola': '01', 'fileid': '1234', 'autor': ''}
   xml = xquery_to_string(proc, str(PROJECT_ROOT / 'res/xquery/groupstatistics.xq'), params=params)
   assert 'id="uloha"' in xml
   assert 'id="info"' not in xml
   assert 'neohodnotene' not in xml
