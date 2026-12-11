# -*- coding: utf-8 -*-
"""
createtests.xsl nekopiruje odpoved/@napoveda_key do testu: cita sa len z banky otazok a tests.xsd ho nepovoluje.
Ostatne atributy a obsah odpovede (aj s formatovanim) ostanu.
"""

from pathlib import Path

import lxml.etree as ET
import xmlschema
from saxonche import PySaxonProcessor

PROJECT_ROOT = Path(__file__).parent.parent
QUESTIONS_FILE = PROJECT_ROOT / 'res/xml/questions/TSTNKEY/TSTNKEY_01.xml'

TRIEDY_XML = '<triedy><trieda id="III.T"><student meno="Ján" priezvisko="Žiak"/></trieda></triedy>'

QUESTIONS_XML = """\
<?xml version='1.1' encoding='UTF-8'?>
<kapitola predmet="TSTNKEY" id="01" nazov="Test">
   <kategoria id="kat1" pocet="1" body="1">
      <otazka id="q-1" pocet="2" pomer="1:1">
         <znenie>Ktorý účet je správca?</znenie>
         <odpoved spravna="1" napoveda_key="root"><bold>root</bold></odpoved>
         <odpoved spravna="0">guest</odpoved>
         <napoveda pre="root">Kto má UID 0?</napoveda>
      </otazka>
   </kategoria>
</kapitola>
"""


def test_odpoved_v_teste_nema_napoveda_key():
   QUESTIONS_FILE.parent.mkdir(parents=True, exist_ok=True)
   QUESTIONS_FILE.write_text(QUESTIONS_XML, encoding='utf-8')
   try:
      with PySaxonProcessor(license=False) as proc:
         xsltproc = proc.new_xslt30_processor()
         parametre = {'seed_ext': 'testseed', 'predmet': 'TSTNKEY', 'trieda': 'III.T', 'skupina': '',
            'kapitola': '01', 'start': '', 'stop': '', 'fileid': 'test', 'autor': ''}
         for nazov, hodnota in parametre.items():
            xsltproc.set_parameter(nazov, proc.make_string_value(hodnota))
         xsltproc.set_parameter('anonymne', proc.make_boolean_value(False))
         xsltproc.set_parameter('identita', proc.make_boolean_value(False))
         xsltproc.set_cwd(str(PROJECT_ROOT))
         executable = xsltproc.compile_stylesheet(stylesheet_file='./res/xslt/createtests.xsl')
         vysledok = executable.transform_to_string(xdm_node=proc.parse_xml(xml_text=TRIEDY_XML))
   finally:
      QUESTIONS_FILE.unlink(missing_ok=True)
      QUESTIONS_FILE.parent.rmdir()
   koren = ET.fromstring(vysledok.encode())
   odpovede = koren.findall('.//test/otazka/odpoved')
   assert len(odpovede) == 2
   assert all(o.get('napoveda_key') is None for o in odpovede)
   spravna = next(o for o in odpovede if o.get('spravna') == '1')
   assert spravna.findtext('bold') == 'root'
   schema = xmlschema.XMLSchema11(str(PROJECT_ROOT / 'res/xsd/tests.xsd'))
   assert schema.is_valid(koren)
