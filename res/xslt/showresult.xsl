<?xml version="1.1" encoding="UTF-8"?>
<xsl:stylesheet version="3.0" xml:lang="sk"
   xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
   xmlns:xs="http://www.w3.org/2001/XMLSchema"
   xmlns:my="http://www.spsjm.sk">
<xsl:output method="html" version="5" indent="yes" encoding="UTF-8"/>

<xsl:import href="grading.xsl"/>
<xsl:import href="head.xsl"/>
<xsl:import href="common_html.xsl"/>

<xsl:template match="test">
   <xsl:variable name="testid" select="@id"/>
   <xsl:variable name="riestest" select="my:riestest(.)"/>
   <xsl:variable name="sucetmaxbodov" select="my:sucetmaxbodov(.)"/>
   <xsl:variable name="sucetspravnychbodov" select="my:sucetspravnychbodov(.)"/>
   <xsl:variable name="ziskanepercenta" select="my:ziskanepercenta(.)"/>
   <xsl:variable name="znamka" select="my:znamka($ziskanepercenta, my:stupnica(.))"/>
   <xsl:variable name="stupnica" select="my:stupnica(.)"/>
   <!-- otazky s automatickym hodnotenim (MCQ, tabulka) nemaju pole na body, showresult.js ich pripocita k rucnym -->
   <xsl:variable name="auto" select="otazka[not(@rating)][exists(odpoved) or exists(tabulka)]"/>
   <xsl:variable name="autobody" select="sum(for $o in $auto return my:otazkaziskanebodypresne($o, $riestest))"/>
   <xsl:variable name="automax" select="sum(for $o in $auto[not(@bonus)] return xs:decimal($o/@body))"/>

   <html lang="sk">
      <head>
         <title>
            <xsl:if test="@meno">
               <xsl:text> </xsl:text>
               <xsl:value-of select="@meno"/>
            </xsl:if>
            <xsl:if test="@priezvisko">
               <xsl:text> </xsl:text>
               <xsl:value-of select="@priezvisko"/>
            </xsl:if>
            <xsl:if test="not(@meno or @priezvisko)">
               <xsl:text> </xsl:text>
               <xsl:value-of select="@id"/>
            </xsl:if>
         </title>
         <meta name="description" content="Stránka písomkového servera"/>
         <meta http-equiv="Content-Type" content="application/xhtml+xml; charset=UTF-8"/>
         <meta name="viewport" content="width=device-width, initial-scale=1"/>
         <link rel="icon" type="image/svg+xml" href="/pubres/img/faviconP.svg"/>
         <xsl:call-template name="cdn-css"/>
         <link rel="stylesheet" type="text/css" href="/pubres/css/testy.css"/>
      </head>
      <body>
         <div id="hlavicka" class="neviditelny" kluc="{$testid}" predmet="{../@predmet}" trieda="{../@trieda}" skupina="{../@skupina}" kapitola="{../@kapitola}" fileid="{../@fileid}" dat="{$riestest/@dat}"/>
         <div class="flex-container-icon bg-info-subtle">
            <div>
               <a href="/admin/downloadresult/{$testid}"><i class="bi bi-download" title="Download result"/></a>
            </div>
            <div>
               <a href="/admin/{$testid}"><i class="bi bi-pencil-square" title="End evaluation"/></a>
            </div>
            <div>
               <a id="ai-evaluate-btn" href="#"><i class="bi bi-robot" title="AI evaluation"/></a>
            </div>
            <div>
               <a href="/admin?predmet={../@predmet}"><i class="bi bi-house" title="Home"/></a>
            </div>
         </div>
         <div class="flex-container-head">
            <div class="flex-container-head-part bg-info-subtle">
               <div class="bold">
                  <xsl:if test="@meno or @priezvisko">
                     <xsl:text>Meno:</xsl:text>
                     <xsl:if test="@meno">
                        <xsl:text> </xsl:text>
                        <xsl:value-of select="@meno"/>
                     </xsl:if>
                     <xsl:if test="@priezvisko">
                        <xsl:text> </xsl:text>
                        <xsl:value-of select="@priezvisko"/>
                     </xsl:if>
                  </xsl:if>
                  <xsl:if test="not(@meno or @priezvisko)">
                     <xsl:text>Kód: </xsl:text>
                     <xsl:value-of select="@id"/>
                  </xsl:if>
               </div>
               <div class="bold">
                  <xsl:text>Trieda:</xsl:text>
                  <xsl:if test="@trieda">
                     <xsl:text> </xsl:text>
                     <xsl:value-of select="@trieda"/>
                  </xsl:if>
                  <xsl:if test="not(@trieda) and ../@trieda">
                     <xsl:text> </xsl:text>
                     <xsl:value-of select="../@trieda"/>
                  </xsl:if>
               </div>
               <div class="bold">
                  <xsl:text>Dátum:</xsl:text>
                  <xsl:text> </xsl:text>
                  <xsl:if test="$riestest/@dat">
                     <xsl:value-of select="$riestest/@dat"/>
                  </xsl:if>
                  <xsl:if test="not($riestest/@dat)">
                     <xsl:text>-</xsl:text>
                  </xsl:if>
               </div>
            </div>
            <div id="vyhodnotenie" class="flex-container-head-part znamka-{$znamka}" data-min1="{$stupnica/@min1}" data-min2="{$stupnica/@min2}" data-min3="{$stupnica/@min3}" data-min4="{$stupnica/@min4}" data-auto-body="{$autobody}" data-auto-max="{$automax}">
               <div class="bold">Hodnotenie: <span id="pocetbodov"><xsl:value-of select="my:body-text($sucetspravnychbodov)"/></span>/<xsl:value-of select="my:body-text($sucetmaxbodov)"/>
                  <xsl:text> (</xsl:text><span id="pocetpercent"><xsl:value-of select="my:percent-text($ziskanepercenta)"/></span>%)
               </div>
               <div class="bold" >Známka: <span id="znamka"><xsl:value-of select="$znamka"/></span></div>
            </div>
         </div>
         <xsl:apply-templates select="pokyny" mode="head"/>
         <form id="odpovede">
            <div class="flex-container-table">
               <xsl:apply-templates select="otazka">
                  <xsl:with-param name="rtest" select="$riestest" tunnel="yes"/>
               </xsl:apply-templates>
            </div>
            <xsl:apply-templates select="pokyny" mode="tail"/>
            <div class="centrovane"><button type="submit" id="ulozit" class="btn btn-outline-primary">Uložiť</button></div>
         </form>
         <xsl:call-template name="cdn-js"/>
         <script src="/pubres/js/utils.js"><xsl:comment>MyUtils</xsl:comment></script>
         <script src="/pubres/js/showresult.js"><xsl:comment>MyJS</xsl:comment></script>
      </body>
   </html>
</xsl:template>

<xsl:template match="pokyny" mode="head">
   <xsl:if test="head">
      <div class="pokyny bold"><xsl:apply-templates select="head"/></div>
   </xsl:if>
</xsl:template>

<xsl:template match="head | tail">
   <div><xsl:apply-templates/></div>
</xsl:template>

<xsl:template match="pokyny" mode="tail">
   <xsl:if test="tail">
      <div class="pokyny bold"><xsl:apply-templates select="tail"/></div>
   </xsl:if>
</xsl:template>

<xsl:template match="otazka">
   <xsl:param name="rtest" tunnel="yes"/>
   <xsl:variable name="idotazky" select="@id"/>
   <div class="flex-container-table-otazka">
      <xsl:variable name="hodnota">
         <xsl:value-of select="$rtest/otazka[@id = $idotazky]/@body"/>
      </xsl:variable>
      <xsl:variable name="body">
         <xsl:if test="$hodnota castable as xs:decimal">
            <xsl:value-of select="$hodnota"/>
         </xsl:if>
         <xsl:if test="not($hodnota castable as xs:decimal)">
            <xsl:text>0</xsl:text>
         </xsl:if>
      </xsl:variable>
      <xsl:variable name="farba" select="if (@bonus) then 'bg-warning-subtle' else 'bg-info-subtle'"/>
      <xsl:variable name="zaciatok" select="if (@bonus) then 'bh' else 'h'"/>
      <xsl:variable name="je_rating_formular" select="exists(ancestor::testy//otazka[@rating])"/>
      <xsl:variable name="informacna" select="my:informacnaotazka(.) and not($je_rating_formular)"/>
      <div class="flex-container-table-znenie {$farba}">
         <div class="prvy">
            <xsl:if test="not(odpoved) and not(tabulka) and not($je_rating_formular) and not($informacna)">
               <div><input type="number" inputmode="decimal" class="form-control" id="{$zaciatok}_{@id}" name="{$zaciatok}_{@id}" min="0" max="{@body}" step="any" value="{$body}"/></div>
            </xsl:if>
            <xsl:if test="odpoved or tabulka or $je_rating_formular">
               <div class="radio col-up">
                  <input type="radio" name="h{@id}" value="bg-success-subtle" form="">✓</input>
               </div>
               <div class="radio col-up">
                  <input type="radio" name="h{@id}" value="bg-danger-subtle" form="">✗</input>
               </div>
               <div class="radio col-up">
                  <input type="radio" name="h{@id}" value="{$farba}" checked="true" form="">?</input>
               </div>
            </xsl:if>
         </div>
         <div class="posledny okraj">
            <div class="bold znenie otazka-header">
               <span>
                  <xsl:if test="@bonus"><xsl:text>Bonusová </xsl:text><xsl:number count="otazka[@bonus]" format="1: "/></xsl:if>
                  <xsl:if test="not(@bonus)"><xsl:number count="otazka" format="01. "/></xsl:if>
                  <xsl:apply-templates select="znenie"/>
               </span>
               <xsl:if test="odpoved and not($je_rating_formular) and normalize-space($rtest/otazka[@id = $idotazky]) != '' and normalize-space($rtest/otazka[@id = $idotazky]) != '-'">
                  <span class="otazka-ikony"><i class="bi bi-circle-fill text-success odpovedane-vysledok" title="Odpovedané"/></span>
               </xsl:if>
            </div>
         </div>
      </div>
      <xsl:if test="not($informacna)">
         <div class="flex-container-table-odpoved">
            <xsl:variable name="vybodpoved" select="$rtest/otazka[@id = $idotazky]"/>
            <xsl:if test="odpoved and not($je_rating_formular)">
               <xsl:apply-templates select="odpoved[position() mod 2 = 1]" mode="row">
                  <xsl:with-param name="vybodpoved" select="$vybodpoved" tunnel="yes"/>
               </xsl:apply-templates>
            </xsl:if>
            <xsl:if test="@rating">
               <!-- zobraz vybranú hviezdičku read-only -->
               <div>
                  <div class="rating-wrap">
                     <xsl:for-each select="1 to 5">
                        <i class="bi bi-star-fill {if (string($vybodpoved) != '' and xs:integer(.) &lt;= xs:integer(string($vybodpoved))) then 'text-warning' else 'text-secondary opacity-25'}"/>
                     </xsl:for-each>
                  </div>
               </div>
            </xsl:if>
            <xsl:if test="not(odpoved) and not(@rating) and not(tabulka)">
               <div><input type="text" class="form-control" id="{@id}" name="{@id}" size="83" value="{$vybodpoved}" readonly="true"/></div>
            </xsl:if>
            <xsl:if test="tabulka">
               <div class="odpoved-siroka tabulka-obal">
                  <xsl:apply-templates select="tabulka">
                     <xsl:with-param name="rezim" select="'vysledok'"/>
                     <xsl:with-param name="hodnoty" select="tokenize(string($vybodpoved), '\|')"/>
                  </xsl:apply-templates>
                  <div class="tabulka-body">Body: <xsl:value-of select="my:body-text(my:bodytabulka(., $rtest))"/>/<xsl:value-of select="my:body-text(@body)"/></div>
               </div>
            </xsl:if>
         </div>
      </xsl:if>
      <xsl:if test="not($informacna)">
         <div class="flex-container-table-znenie">
            <div class="prvy bold vystredene">
               Komentár:
            </div>
            <xsl:variable name="komentar" select="$rtest/otazka[@id = $idotazky]/@koment"/>
            <div class="posledny okraj">
               <input type="text" class="form-control" id="k_{@id}" name="k_{@id}" size="83" value="{$komentar}"/>
            </div>
         </div>
      </xsl:if>
   </div>
</xsl:template>

<xsl:template match="znenie">
   <xsl:apply-templates select="node()[not(self::obrazok)]"/>
   <xsl:if test="../@body and ../@body != 0"> (<xsl:value-of select="my:body-text(../@body)"/>b)</xsl:if>
   <xsl:if test="not(../@body)"> (1b)</xsl:if>
   <xsl:apply-templates select="obrazok"/>
</xsl:template>

<xsl:template match="odpoved" mode="row">
   <xsl:apply-templates select="self::*|following-sibling::odpoved[position() &lt; 2]"/>
</xsl:template>

<xsl:template match="odpoved">
   <xsl:param name="vybodpoved" tunnel="yes"/>
   <div>
      <xsl:variable name="pismodpoved">
         <xsl:number count="odpoved" format="a"/>
      </xsl:variable>
      <span class="odp-riadok">
         <span class="bold">
            <xsl:if test="@spravna = 1">
               <xsl:attribute name="class">bold bg-warning</xsl:attribute>
            </xsl:if>
            <xsl:if test="@spravna = 1 and $pismodpoved = $vybodpoved">
               <xsl:attribute name="class">bold bg-success</xsl:attribute>
            </xsl:if>
            <xsl:if test="@spravna = 0 and $pismodpoved = $vybodpoved">
               <xsl:attribute name="class">bold bg-danger</xsl:attribute>
            </xsl:if>
            <xsl:value-of select="$pismodpoved"/><xsl:text>)</xsl:text>
         </span>
         <xsl:text> </xsl:text>
         <span class="odp-telo"><xsl:apply-templates/></span>
      </span>
   </div>
</xsl:template>

</xsl:stylesheet>
