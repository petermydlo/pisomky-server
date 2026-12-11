<?xml version="1.1" encoding="UTF-8"?>
<xsl:stylesheet version="3.0" xml:lang="sk"
   xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
   xmlns:xs="http://www.w3.org/2001/XMLSchema"
   xmlns:my="http://www.spsjm.sk">

<xsl:import href="scale.xsl"/>
<xsl:import href="formatbodov.xsl"/>

<xsl:key name="ttest" match="test" use="@id"/>

<xsl:function name="my:adresa" as="xs:string">
   <xsl:param name="testnode" as="element()"/>
   <xsl:sequence select="concat('../xml/answers/', $testnode/@predmet, '/', $testnode/@predmet, '_', $testnode/@trieda, $testnode/@skupina, '_', $testnode/@kapitola, if ($testnode/@fileid != '') then concat('_', $testnode/@fileid) else '', '.xml')"/>
</xsl:function>

<xsl:function name="my:vybtesty" as="document-node()">
   <xsl:param name="testnode" as="element()"/>
   <xsl:variable name="adresa" select="if (local-name($testnode) = 'test') then my:adresa($testnode/..) else my:adresa($testnode)"/>
   <xsl:choose>
      <xsl:when test="doc-available($adresa)">
         <xsl:sequence select="doc($adresa)"/>
      </xsl:when>
      <xsl:otherwise>
         <xsl:document>
            <odpovede><test id="0"/></odpovede>
         </xsl:document>
      </xsl:otherwise>
   </xsl:choose>
</xsl:function>

<xsl:function name="my:riestest" as="element()?">
   <xsl:param name="testnode" as="element()"/>
   <xsl:sequence select="key('ttest', $testnode/@id, my:vybtesty($testnode))"/>
</xsl:function>

<xsl:function name="my:sucetmaxbodov" as="xs:decimal">
   <xsl:param name="testnode" as="element()"/>
   <xsl:sequence select="sum(for $q in $testnode/otazka[not(@bonus)][not(@rating)] return xs:decimal($q/@body))"/>
</xsl:function>

<xsl:function name="my:sucetspravnychbodov" as="xs:decimal">
   <xsl:param name="testnode" as="element()"/>
   <xsl:variable name="riestest" select="my:riestest($testnode)"/>
   <xsl:variable name="polespravnychbodovs">
      <xsl:apply-templates select="$testnode/otazka[not(@rating)]" mode="ziskanebody">
         <xsl:with-param name="rtest" select="$riestest" tunnel="yes"/>
      </xsl:apply-templates>
   </xsl:variable>
   <xsl:sequence select="sum(for $i in tokenize($polespravnychbodovs) return xs:decimal($i))"/>
</xsl:function>

<xsl:function name="my:ziskanepercenta" as="xs:decimal">
   <xsl:param name="testnode" as="element()"/>
   <xsl:sequence select="if (my:sucetmaxbodov($testnode) > 0) then my:sucetspravnychbodov($testnode) div my:sucetmaxbodov($testnode) * 100 else 0"/>
</xsl:function>

<!-- Presné hodnotenie vrátane otvorených otázok s ručne prideleným @body (zrkadlí res/xquery/score.xq) -->

<xsl:function name="my:otvorenaotazka" as="xs:boolean">
   <xsl:param name="otazka" as="element()"/>
   <xsl:sequence select="empty($otazka/odpoved) and empty($otazka/tabulka)"/>
</xsl:function>

<!-- Otvorená otázka za 0 b (napr. "Pracujte so serverom ..."): nehodnotí sa, chýbajúca známka neznamená neúplný test -->
<xsl:function name="my:informacnaotazka" as="xs:boolean">
   <xsl:param name="otazka" as="element()"/>
   <xsl:sequence select="my:otvorenaotazka($otazka) and not($otazka/@rating) and xs:decimal($otazka/@body) = 0"/>
</xsl:function>

<!-- Body za tabuľku: @body krát podiel správnych polí (nezaokrúhlené). Odpoveď žiaka je "hodnota|hodnota|...",
      v poradí polí (bunka/@odpoved) v dokumente -->
<xsl:function name="my:bodytabulka" as="xs:decimal">
   <xsl:param name="otazka" as="element()"/>
   <xsl:param name="riestest" as="element()?"/>
   <xsl:variable name="spravne" select="$otazka/tabulka//bunka[@odpoved]/string(@odpoved)"/>
   <xsl:variable name="zadane" select="tokenize(string($riestest/otazka[@id = $otazka/@id]), '\|')"/>
   <xsl:variable name="zhody" select="count(for $i in 1 to count($spravne) return if (normalize-space(($zadane[$i], '')[1]) != '' and lower-case(normalize-space($zadane[$i])) = lower-case(normalize-space($spravne[$i]))) then 1 else ())"/>
   <xsl:sequence select="if (count($spravne) = 0) then 0 else xs:decimal($otazka/@body) * $zhody div count($spravne)"/>
</xsl:function>

<xsl:function name="my:otazkaziskanebodypresne" as="xs:decimal">
   <xsl:param name="otazka" as="element()"/>
   <xsl:param name="riestest" as="element()?"/>
   <xsl:variable name="odpovedotazka" select="$riestest/otazka[@id = $otazka/@id]"/>
   <xsl:choose>
      <xsl:when test="exists($otazka/tabulka)">
         <xsl:sequence select="my:bodytabulka($otazka, $riestest)"/>
      </xsl:when>
      <xsl:when test="my:otvorenaotazka($otazka)">
         <xsl:sequence select="xs:decimal(($odpovedotazka/@body, 0)[1])"/>
      </xsl:when>
      <xsl:otherwise>
         <xsl:variable name="spravnaodpoved">
            <xsl:apply-templates select="$otazka/odpoved" mode="spravnebody"/>
         </xsl:variable>
         <xsl:sequence select="if ($odpovedotazka/text() = $spravnaodpoved) then xs:decimal($otazka/@body) else 0"/>
      </xsl:otherwise>
   </xsl:choose>
</xsl:function>

<xsl:function name="my:sucetziskanychbodovpresne" as="xs:decimal">
   <xsl:param name="testnode" as="element()"/>
   <xsl:param name="riestest" as="element()?"/>
   <xsl:sequence select="sum(for $o in $testnode/otazka[not(@rating)] return my:otazkaziskanebodypresne($o, $riestest))"/>
</xsl:function>

<xsl:function name="my:testneuplny" as="xs:boolean">
   <xsl:param name="testnode" as="element()"/>
   <xsl:param name="riestest" as="element()?"/>
   <xsl:sequence select="some $o in $testnode/otazka[not(@rating)] satisfies (my:otvorenaotazka($o) and not(my:informacnaotazka($o)) and empty($riestest/otazka[@id = $o/@id]/@body))"/>
</xsl:function>

<xsl:function name="my:ziskanepercentapresne" as="xs:decimal">
   <xsl:param name="testnode" as="element()"/>
   <xsl:variable name="riestest" select="my:riestest($testnode)"/>
   <xsl:variable name="maximum" select="my:sucetmaxbodov($testnode)"/>
   <xsl:sequence select="if ($maximum > 0) then min((my:sucetziskanychbodovpresne($testnode, $riestest), $maximum)) div $maximum * 100 else 0"/>
</xsl:function>

<xsl:template match="otazka" mode="ziskanebody">
   <xsl:param name="rtest" tunnel="yes"/>
   <xsl:variable name="idotazky" select="@id"/>
   <xsl:variable name="ziakovaodpoved" select="$rtest/otazka[@id = $idotazky]/text()"/>
   <xsl:variable name="spravnaodpoved">
      <xsl:apply-templates select="odpoved" mode="spravnebody"/>
   </xsl:variable>

   <xsl:if test="exists(tabulka)">
      <xsl:sequence select="my:bodytabulka(., $rtest)"/>
   </xsl:if>
   <xsl:if test="empty(tabulka) and $ziakovaodpoved = $spravnaodpoved">
      <xsl:sequence select="xs:decimal(@body)"/>
   </xsl:if>
</xsl:template>

<xsl:template match="odpoved" mode="spravnebody">
   <xsl:if test="@spravna = 1">
      <xsl:number count="odpoved" format="a"/>
   </xsl:if>
</xsl:template>

</xsl:stylesheet>
