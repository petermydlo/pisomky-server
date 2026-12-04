# -*- coding: utf-8 -*-
"""
Odkaz <ref> na kategoriu v createtests.xsl musi ukazat na otazku, ktoru ziak naozaj dostal.
"""

from pathlib import Path

import lxml.etree as ET
from saxonche import PySaxonProcessor

PROJECT_ROOT = Path(__file__).parent.parent
QUESTIONS_FILE = PROJECT_ROOT / 'res/xml/questions/TSTREF/TSTREF_01.xml'

TRIEDY_XML = '<triedy><trieda id="III.T">{}</trieda></triedy>'.format(
   ''.join(f'<student meno="Ján" priezvisko="Žiak{i}"/>' for i in range(20)))

QUESTIONS_XML = """\
<?xml version='1.1' encoding='UTF-8'?>
<kapitola predmet="TSTREF" id="01" nazov="Test">
   <kategoria id="kat-varianty" pocet="1">
      <otazka id="q-1"><znenie>Variant 1</znenie></otazka>
      <otazka id="q-2"><znenie>Variant 2</znenie></otazka>
   </kategoria>
   <kategoria id="kat-bonus" pocet="1" bonus="1">
      <otazka id="q-bonus"><znenie>Úlohu <ref id="kat-varianty"/> urobte inak.</znenie></otazka>
   </kategoria>
</kapitola>
"""


def test_odkaz_na_kategoriu_ukazuje_na_vybranu_otazku():
   QUESTIONS_FILE.parent.mkdir(parents=True, exist_ok=True)
   QUESTIONS_FILE.write_text(QUESTIONS_XML, encoding='utf-8')
   try:
      with PySaxonProcessor(license=False) as proc:
         xsltproc = proc.new_xslt30_processor()
         parametre = {'seed_ext': 'testseed', 'predmet': 'TSTREF', 'trieda': 'III.T', 'skupina': '',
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
   testy = ET.fromstring(vysledok.encode()).findall('.//test')
   assert len(testy) == 20
   vybrane = set()
   for test in testy:
      otazka = test.find('otazka')
      odkaz = test.find('.//ref')
      assert otazka is not None and odkaz is not None
      vybrane.add(otazka.get('id'))
      assert odkaz.get('id') == otazka.get('id')
   assert vybrane == {'q-1', 'q-2'}
