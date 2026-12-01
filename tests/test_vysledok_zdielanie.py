# -*- coding: utf-8 -*-
"""Stránka s bodovým výsledkom (GET /{kluc} po skončení testu): predmet, názov kapitoly a tlačidlo zdieľania."""

import pytest
from saxonche import PySaxonProcessor

import app.main as main
from app.utils import nazov_kapitoly
from http_klient import http

TESTY_XML = """<?xml version='1.0' encoding='utf-8'?>
<testy predmet="MAT" trieda="1A" skupina="" kapitola="01" fileid="ab12">
   <test id="K1"/>
</testy>
"""


@pytest.fixture
def klient(tmp_path, monkeypatch):
   (tmp_path / 'res/xml/tests/MAT').mkdir(parents=True)
   (tmp_path / 'res/xml/tests/MAT/MAT_1A_01_ab12.xml').write_text(TESTY_XML, encoding='utf-8')
   (tmp_path / 'res/xml/questions/MAT').mkdir(parents=True)
   (tmp_path / 'res/xml/questions/MAT/MAT_01.xml').write_text('<kapitola predmet="MAT" id="01" nazov="Zlomky"/>', encoding='utf-8')
   monkeypatch.chdir(tmp_path)
   monkeypatch.setattr(main, 'get_time_state', lambda *a: 'after')
   monkeypatch.setattr(main, 'store_mcq_scores', lambda *a: None)
   monkeypatch.setattr(main, 'je_odhalene', lambda *a: False)
   with PySaxonProcessor(license=False) as proc:
      with http(user=None, proc=proc) as k:
         yield k


def _skore(monkeypatch, neuplne):
   skore = {'ziskane': '18', 'maximum': '20', 'percento': '90', 'neuplne': neuplne, 'znamka': '1'}
   monkeypatch.setattr(main, 'get_score', lambda *a: skore)


def test_vysledok_ukaze_predmet_kapitolu_a_zdielanie(klient, monkeypatch):
   _skore(monkeypatch, False)
   text = klient.get('/K1').text
   assert '<div id="vysledokPredmet">MAT</div>' in text
   assert '<div id="vysledokKapitola">Zlomky</div>' in text
   assert 'id="zdielat"' in text
   assert '/pubres/js/zdielanie.js' in text


def test_neuplny_vysledok_sa_neda_zdielat(klient, monkeypatch):
   _skore(monkeypatch, True)
   text = klient.get('/K1').text
   assert 'Zlomky' in text
   assert 'id="zdielat"' not in text
   assert 'zdielanie.js' not in text


@pytest.mark.parametrize('obsah', [None, '<kapitola predmet="MAT" id="02"/>', '<kapitola'])
def test_nazov_kapitoly_bez_nazvu_je_cislo(tmp_path, monkeypatch, obsah):
   (tmp_path / 'res/xml/questions/MAT').mkdir(parents=True)
   if obsah is not None:
      (tmp_path / 'res/xml/questions/MAT/MAT_02.xml').write_text(obsah, encoding='utf-8')
   monkeypatch.chdir(tmp_path)
   assert nazov_kapitoly('MAT', '02') == '02'
