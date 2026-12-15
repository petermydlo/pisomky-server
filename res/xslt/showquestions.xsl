<?xml version="1.1" encoding="UTF-8"?>
<xsl:stylesheet version="3.0" xml:lang="sk"
   xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
   xmlns:xs="http://www.w3.org/2001/XMLSchema"
   xmlns:my="http://www.spsjm.sk"
   exclude-result-prefixes="my">
<xsl:output method="html" version="5" indent="yes" encoding="UTF-8"/>

<xsl:import href="head.xsl"/>
<xsl:import href="common_html.xsl"/>
<xsl:import href="formatbodov.xsl"/>

<xsl:param name="predmet"/>
<xsl:param name="statistika"/>
<xsl:param name="can_create" as="xs:boolean" select="false()"/>
<xsl:param name="can_edit" as="xs:boolean" select="false()"/>
<xsl:param name="can_delete" as="xs:boolean" select="false()"/>

<!-- pouzite_otazka_id: id vsetkych otazok, ktore su niekde v tests/ predmetu -
     pouziva sa na disabled stav mazacej ikony kapitoly (kapitola nema soft-delete).
     Kolekcia sa cita nad celym tests/ (vzdy existuje), nie nad tests/{predmet}
     podadresarom (ten nemusi existovat, ak predmet este nema vygenerovane testy). -->
<xsl:variable name="pouzite_otazka_id" select="collection('../xml/tests?select=*.xml;recurse=yes;on-error=ignore')/testy[@predmet = $predmet]//otazka/@id"/>

<!-- rovnake pravidlo ako normalizuj_vzor() v app/utils.py: odstranenie odsadenia
     z formatovania XML pri zachovani relativneho odsadenia riadkov -->
<xsl:function name="my:normalizuj-vzor" as="xs:string">
   <xsl:param name="text" as="xs:string"/>
   <xsl:variable name="novy_riadok" select="matches($text, '^[ \t]*\n')"/>
   <xsl:variable name="riadky" select="tokenize(replace(replace($text, '^\s*\n', ''), '\s+$', ''), '\n')"/>
   <xsl:variable name="prvy" select="if ($novy_riadok) then () else replace(head($riadky), '^\s+', '')"/>
   <xsl:variable name="odsadzane" select="if ($novy_riadok) then $riadky else tail($riadky)"/>
   <xsl:variable name="odsadenie" select="(min(for $r in $odsadzane[normalize-space()] return string-length($r) - string-length(replace($r, '^\s+', ''))), 0)[1]"/>
   <xsl:sequence select="string-join(($prvy, for $r in $odsadzane return if (normalize-space($r)) then substring($r, $odsadenie + 1) else ''), '&#10;')"/>
</xsl:function>

<xsl:template name="xsl:initial-template">
   <xsl:variable name="stat" select="if ($statistika != '') then doc($statistika) else ()"/>
   <html lang="sk">
      <head>
         <title>Prehľad otázok</title>
         <meta name="description" content="Prehľad otázok"/>
         <meta http-equiv="Content-Type" content="application/xhtml+xml; charset=UTF-8"/>
         <meta name="viewport" content="width=device-width, initial-scale=1"/>
         <link rel="icon" type="image/svg+xml" href="/pubres/img/faviconP.svg"/>
         <xsl:call-template name="cdn-css"/>
         <link rel="stylesheet" type="text/css" href="/pubres/css/testy.css"/>
      </head>
      <body>
         <div class="flex-container-icon bg-info-subtle">
            <div>
               <a href="/admin?predmet={$predmet}"><i class="bi bi-house" title="Home"/></a>
            </div>
         </div>
         <div class="flex-container-tab">
            <div class="nav nav-tabs bg-info-subtle bold nav-tabs-list">
               <xsl:for-each-group select="collection(concat('../xml/questions/', $predmet, '?select=*.xml;on-error=ignore'))" group-by="/kapitola/@id">
                  <xsl:sort select="current-grouping-key()" data-type="text" order="ascending"/>
                  <xsl:variable name="id_kap" select="/kapitola/@id"/>
                  <xsl:variable name="id_otazok" select="current-group()/kapitola//otazka/@id"/>
                  <xsl:variable name="body_kap" select="sum($stat/statistika/otazka[@id = $id_otazok]/@body)"/>
                  <xsl:variable name="maxbody_kap" select="sum($stat/statistika/otazka[@id = $id_otazok]/@maxbody)"/>
                  <xsl:variable name="kapitola_pouzita" select="exists(current-group()/kapitola//otazka/@id[. = $pouzite_otazka_id])"/>
                  <div>
                     <a class="nav-link navbar-brand" data-bs-toggle="tab" href="#{$id_kap}">
                     <xsl:if test="position() = 1">
                        <xsl:attribute name="class">nav-link navbar-brand active</xsl:attribute>
                     </xsl:if>
                     Kapitola: <xsl:value-of select="$id_kap"/>
                     <xsl:if test="$maxbody_kap > 0">
                        <xsl:text> (</xsl:text>
                        <xsl:value-of select="my:percent-text($body_kap div $maxbody_kap * 100)"/>
                        <xsl:text>%)</xsl:text>
                     </xsl:if>
                     </a>
                     <xsl:if test="$can_edit or $can_delete">
                        <span class="penIcon editActions editActions-kapitola">
                           <xsl:if test="$can_edit">
                              <i class="bi bi-pencil editKapitolaIcon" data-predmet="{$predmet}" data-id="{$id_kap}" data-nazov="{/kapitola/@nazov}" title="Upraviť kapitolu"/>
                           </xsl:if>
                           <xsl:if test="$can_delete">
                              <xsl:choose>
                                 <xsl:when test="$kapitola_pouzita">
                                    <i class="bi bi-trash delKapitolaIcon disabled" title="Kapitola obsahuje použité otázky, nedá sa zmazať"/>
                                 </xsl:when>
                                 <xsl:otherwise>
                                    <i class="bi bi-trash delKapitolaIcon" data-predmet="{$predmet}" data-id="{$id_kap}" title="Zmazať kapitolu"/>
                                 </xsl:otherwise>
                              </xsl:choose>
                           </xsl:if>
                        </span>
                     </xsl:if>
                  </div>
               </xsl:for-each-group>
            </div>
            <div class="addKapitolaWrap">
               <xsl:if test="$can_create">
                  <i class="bi bi-plus-circle addKapitolaIcon" data-predmet="{$predmet}" title="Pridať kapitolu"/>
               </xsl:if>
            </div>
         </div>
         <div class="okraj bold bg-info predmet-row">
            <div class="stlpce-hlavicka">
               <div class="stlpec-hlavicka">
                  <i class="bi bi-lightbulb" title="AI nápoveda povolená (zaškrtnuté) alebo zakázaná"/>
                  <input type="checkbox" class="napoveda-check form-check-input" id="napoveda-kapitola" data-typ="kapitola" data-predmet="{$predmet}" title="AI nápoveda všetkých otázok aktívnej kapitoly">
                     <xsl:if test="not($can_edit)">
                        <xsl:attribute name="disabled">disabled</xsl:attribute>
                     </xsl:if>
                  </input>
               </div>
               <div class="stlpec-hlavicka">
                  <i class="bi bi-pause-circle" title="Žrebuje sa (zaškrtnuté) alebo je pozastavené"/>
               </div>
            </div>
            <span>Predmet: <xsl:call-template name="predmet-icon"><xsl:with-param name="predmet" select="$predmet"/></xsl:call-template><xsl:value-of select="$predmet"/></span>
            <div class="addKategoriaWrap">
               <xsl:if test="$can_create">
                  <i class="bi bi-plus-circle addKategoriaIcon" data-predmet="{$predmet}" title="Pridať kategóriu do aktívnej kapitoly"/>
               </xsl:if>
            </div>
         </div>
         <div class="tab-content">
            <xsl:for-each-group select="collection(concat('../xml/questions/', $predmet, '?select=*.xml;on-error=ignore'))" group-by="/kapitola/@id">
               <xsl:sort select="current-grouping-key()" data-type="text" order="ascending"/>
               <div class="tab-pane" id="{/kapitola/@id}">
                  <xsl:if test="position() = 1">
                     <xsl:attribute name="class">tab-pane active</xsl:attribute>
                  </xsl:if>
                  <div class="flex-container-table">
                     <xsl:if test="current-group()/kapitola/pokyny/head">
                        <div class="okraj bold bg-info bg-opacity-50" role="button" data-bs-toggle="collapse" data-bs-target=".h{generate-id()}">Heads</div>
                           <xsl:apply-templates select="current-group()/kapitola/pokyny" mode="head">
                              <xsl:with-param name="id" select="concat('h', generate-id())"/>
                           </xsl:apply-templates>
                     </xsl:if>
                     <xsl:if test="current-group()/kapitola/pokyny/tail">
                        <div class="okraj bold bg-info bg-opacity-50" role="button" data-bs-toggle="collapse" data-bs-target=".t{generate-id()}">Tails</div>
                           <xsl:apply-templates select="current-group()/kapitola/pokyny" mode="tail">
                              <xsl:with-param name="id" select="concat('t', generate-id())"/>
                           </xsl:apply-templates>
                     </xsl:if>
                     <xsl:for-each select="current-group()/kapitola/kategoria">
                        <div class="pause-row">
                           <xsl:variable name="vhodne" select="otazka[not(@deprecated) and not(tabulka)]"/>
                           <input type="checkbox" class="napoveda-check form-check-input flex-shrink-0" data-id="{@id}" data-typ="kategoria" title="AI nápoveda všetkých otázok kategórie">
                              <xsl:if test="@deprecated='1' or empty($vhodne) or not($can_edit)">
                                 <xsl:attribute name="disabled">disabled</xsl:attribute>
                              </xsl:if>
                              <xsl:if test="not(@deprecated='1') and exists($vhodne) and empty($vhodne[not(@s_napovedou='1')])">
                                 <xsl:attribute name="checked">checked</xsl:attribute>
                              </xsl:if>
                           </input>
                           <xsl:choose>
                              <xsl:when test="@deprecated='1'">
                                 <input type="checkbox" class="pause-check form-check-input flex-shrink-0" data-id="{@id}" data-typ="kategoria" disabled="disabled"/>
                              </xsl:when>
                              <xsl:otherwise>
                                 <input type="checkbox" class="pause-check form-check-input flex-shrink-0" data-id="{@id}" data-typ="kategoria">
                                    <xsl:if test="not(@paused='1')">
                                       <xsl:attribute name="checked">checked</xsl:attribute>
                                    </xsl:if>
                                    <xsl:if test="not($can_edit)">
                                       <xsl:attribute name="disabled">disabled</xsl:attribute>
                                    </xsl:if>
                                 </input>
                              </xsl:otherwise>
                           </xsl:choose>
                           <div class="okraj bold {if (@bonus) then 'bg-warning' else 'bg-info'} bg-opacity-50 flex-grow-1 d-flex align-items-center">
                           <span class="kategoria-toggle" role="button" data-bs-toggle="collapse" data-bs-target=".{generate-id()}">
                           <xsl:if test="@deprecated='1'">
                                 <i class="bi bi-x deprecated-kategoria" title="archivovaná"/>
                           </xsl:if>
                           <xsl:if test="@bonus">
                              <i class="bi bi-star-fill" title="bonusová"/>
                           </xsl:if>
                           <xsl:if test="@static">
                              <i class="bi bi-pin-fill" title="statická"/>
                           </xsl:if>
                           <xsl:if test="@bonus or @static">
                              <xsl:text>&#160;</xsl:text>
                           </xsl:if>
                           Kategória: <span class="nazov-alebo-id">
                              <xsl:if test="@nazov"><xsl:attribute name="title"><xsl:value-of select="@id"/></xsl:attribute></xsl:if>
                              <xsl:value-of select="if (@nazov != '') then @nazov else @id"/>
                           </span>
                           <xsl:if test="@body and @body != 0">
                              (<xsl:value-of select="@body"/>b)
                           </xsl:if>
                           <xsl:if test="@body and @body != 0 and @pocet">
                              <xsl:text> </xsl:text>
                           </xsl:if>
                           <xsl:if test="@pocet">
                              [<xsl:value-of select="@pocet"/>]
                           </xsl:if>
                           </span>
                           <xsl:if test="@autor">
                              <span class="ms-auto autor-badge">
                                 <xsl:if test="@nahrada_za"><i class="bi bi-arrow-down-up" title="{@nahrada_za}"/>&#160;</xsl:if>
                                 <xsl:value-of select="@autor"/>
                              </span>
                           </xsl:if>
                           <xsl:if test="$can_create or $can_edit or $can_delete">
                              <span class="penIcon editActions">
                                 <xsl:if test="$can_create">
                                    <i class="bi bi-plus-circle addOtazkaIcon" data-id="{@id}" data-predmet="{$predmet}" title="Pridať otázku"/>
                                 </xsl:if>
                                 <xsl:if test="$can_edit">
                                    <i class="bi bi-pencil editKategoriaIcon" data-id="{@id}" data-predmet="{$predmet}" title="Upraviť kategóriu"/>
                                 </xsl:if>
                                 <xsl:choose>
                                    <xsl:when test="@deprecated='1'">
                                       <xsl:if test="$can_edit">
                                          <i class="bi bi-arrow-counterclockwise restoreKategoriaIcon" data-id="{@id}" data-predmet="{$predmet}" title="Obnoviť kategóriu"/>
                                       </xsl:if>
                                    </xsl:when>
                                    <xsl:otherwise>
                                       <xsl:if test="$can_delete">
                                          <i class="bi bi-trash delKategoriaIcon" data-id="{@id}" data-predmet="{$predmet}" title="Zmazať kategóriu"/>
                                       </xsl:if>
                                    </xsl:otherwise>
                                 </xsl:choose>
                              </span>
                           </xsl:if>
                        </div>
                        </div>
                        <xsl:apply-templates select="otazka">
                           <xsl:with-param name="id" select="generate-id()"/>
                           <xsl:with-param name="stat" select="$stat"/>
                        </xsl:apply-templates>
                     </xsl:for-each>
                  </div>
               </div>
            </xsl:for-each-group>
         </div>
         <xsl:call-template name="cdn-js"/>
         <script src="/pubres/js/showquestions.js"><xsl:comment>MyJS</xsl:comment></script>
         <script src="/pubres/js/utils.js"><xsl:comment>MyUtils</xsl:comment></script>
         <script src="/pubres/js/dialog.js"><xsl:comment>MyJS</xsl:comment></script>
         <script src="/pubres/js/tabulka.js"><xsl:comment>MyJS</xsl:comment></script>
         <script src="/pubres/js/tabulka_editor.js"><xsl:comment>MyJS</xsl:comment></script>
         <script src="/pubres/js/showquestions_edit.js"><xsl:comment>MyJS</xsl:comment></script>
      </body>
   </html>
</xsl:template>

<xsl:template match="pokyny" mode="head">
   <xsl:param name="id"/>
   <xsl:if test="head">
      <div class="okraj bold collapse {$id}"><xsl:apply-templates select="head"/></div>
   </xsl:if>
</xsl:template>

<xsl:template match="head | tail">
   <div><xsl:apply-templates/></div>
</xsl:template>

<xsl:template match="pokyny" mode="tail">
   <xsl:param name="id"/>
   <xsl:if test="tail">
      <div class="okraj bold collapse {$id}"><xsl:apply-templates select="tail"/></div>
   </xsl:if>
</xsl:template>

<xsl:template match="otazka">
   <xsl:param name="id"/>
   <xsl:param name="stat"/>
   <xsl:variable name="otazka_id" select="@id"/>
   <xsl:variable name="stat_otazka" select="$stat/statistika/otazka[@id = $otazka_id]"/>
   <div class="collapse flex-container-table-otazka {$id}">
      <xsl:if test="position() = last()">
         <xsl:attribute name="class">collapse flex-container-table-otazka <xsl:value-of select="$id"/> mb-2</xsl:attribute>
      </xsl:if>
      <div class="pause-row-otazka">
         <input type="checkbox" class="napoveda-check form-check-input flex-shrink-0" data-id="{@id}" data-typ="otazka" data-kategoria="{../@id}">
            <xsl:if test="@deprecated='1' or ../@deprecated='1' or tabulka or not($can_edit)">
               <xsl:attribute name="disabled">disabled</xsl:attribute>
            </xsl:if>
            <xsl:if test="@s_napovedou='1' and not(tabulka)">
               <xsl:attribute name="checked">checked</xsl:attribute>
            </xsl:if>
         </input>
         <xsl:choose>
            <xsl:when test="@deprecated='1' or ../@deprecated='1'">
               <input type="checkbox" class="pause-check form-check-input flex-shrink-0" data-id="{@id}" data-typ="otazka" disabled="disabled"/>
            </xsl:when>
            <xsl:otherwise>
               <input type="checkbox" class="pause-check form-check-input flex-shrink-0" data-id="{@id}" data-typ="otazka" data-kategoria="{../@id}">
                  <xsl:if test="not(@paused='1')">
                     <xsl:attribute name="checked">checked</xsl:attribute>
                  </xsl:if>
                  <xsl:if test="not($can_edit)">
                     <xsl:attribute name="disabled">disabled</xsl:attribute>
                  </xsl:if>
               </input>
            </xsl:otherwise>
         </xsl:choose>
         <div class="okraj flex-container-table-znenie flex-wrap {if (@bonus or ../@bonus) then 'bg-warning-subtle' else 'bg-info-subtle'} flex-grow-1">
         <div class="kval-hviezdicky">
            <xsl:if test="odpoved">
               <i class="bi {if (count(odpoved[@spravna='1']) > 1) then 'bi-star-fill text-warning' else 'bi-star-fill opacity-25 text-secondary'}" title="Správne odpovede"/>
               <i class="bi {if (count(odpoved[not(@spravna='1')]) > 3) then 'bi-star-fill text-warning' else 'bi-star-fill opacity-25 text-secondary'}" title="Nesprávne odpovede"/>
            </xsl:if>
            <xsl:if test="not(odpoved)">
               <i class="bi {if (vzor) then 'bi-star-fill text-warning' else 'bi-star-fill opacity-25 text-secondary'}" title="Vzor"/>
               <i class="bi {if (klucove_slova/slovo) then 'bi-star-fill text-warning' else 'bi-star-fill opacity-25 text-secondary'}" title="Kľúčové slová"/>
            </xsl:if>
            <i class="bi {if (napoveda[not(@pre)]) then 'bi-star-fill text-warning' else 'bi-star-fill opacity-25 text-secondary'}" title="Nápoveda"/>
            <span class="kval-separator"/>
            <i class="bi {if ($stat_otazka and xs:decimal($stat_otazka/@percento) >= 90) then 'bi-star-fill text-warning' else 'bi-star-fill opacity-25 text-secondary'}" title="Úspešnosť ≥ 90%"/>
            <xsl:variable name="idealny_vyber">
               <xsl:choose>
                  <xsl:when test="@static and $stat_otazka/@pocet_vyber_kat">
                     <xsl:value-of select="round(1 div $stat_otazka/@pocet_vyber_kat * 100)"/>
                  </xsl:when>
                  <xsl:when test="not(@static) and $stat_otazka/@pocet_nestatickych_v_kat and $stat_otazka/@pocet_nestatickych_v_kat > 0">
                     <xsl:value-of select="round(($stat_otazka/@pocet_vyber_kat - $stat_otazka/@pocet_statickych_v_kat) div $stat_otazka/@pocet_nestatickych_v_kat div $stat_otazka/@pocet_vyber_kat * 100)"/>
                  </xsl:when>
                  <xsl:otherwise>0</xsl:otherwise>
               </xsl:choose>
            </xsl:variable>
            <i class="bi {if ($idealny_vyber > 0 and $stat_otazka and abs($stat_otazka/@vyber_kat_percento - $idealny_vyber) le max((round($idealny_vyber * 0.1), 10))) then 'bi-star-fill text-warning' else 'bi-star-fill opacity-25 text-secondary'}" title="Rovnomernosť výberu"/>
            <xsl:if test="@autor">
               <span class="ms-auto">
                  <xsl:if test="@nahrada_za"><i class="bi bi-arrow-down-up" title="{@nahrada_za}"/>&#160;</xsl:if>
                  <xsl:value-of select="@autor"/>
               </span>
            </xsl:if>
         </div>
         <xsl:if test="$can_edit or $can_delete">
            <span class="penIcon editActions">
               <xsl:if test="$can_edit">
                  <i class="bi bi-pencil editOtazkaIcon" data-id="{@id}" title="Upraviť otázku"/>
               </xsl:if>
               <xsl:choose>
                  <xsl:when test="@deprecated='1'">
                     <xsl:if test="$can_edit">
                        <i class="bi bi-arrow-counterclockwise restoreOtazkaIcon" data-id="{@id}" title="Obnoviť otázku"/>
                     </xsl:if>
                  </xsl:when>
                  <xsl:otherwise>
                     <xsl:if test="$can_delete">
                        <i class="bi bi-trash delOtazkaIcon" data-id="{@id}" title="Zmazať otázku"/>
                     </xsl:if>
                  </xsl:otherwise>
               </xsl:choose>
            </span>
         </xsl:if>
         <xsl:if test="@deprecated='1' or ../@deprecated='1'">
            <i class="bi bi-x" title="archivovaná"/>
         </xsl:if>
         <xsl:if test="@bonus">
            <i class="bi bi-star-fill" title="bonusová"/>
         </xsl:if>
         <xsl:if test="@static">
            <i class="bi bi-pin-fill" title="statická"/>
         </xsl:if>
         <xsl:if test="@cesta">
            <xsl:value-of select="@cesta"/>
         </xsl:if>
         <xsl:if test="@bonus or @static or @cesta">
            <xsl:text>&#160;</xsl:text>
         </xsl:if>
         <div class="bold znenie">
            <xsl:text>[</xsl:text>
            <span class="nazov-alebo-id">
               <xsl:if test="@nazov"><xsl:attribute name="title"><xsl:value-of select="@id"/></xsl:attribute></xsl:if>
               <xsl:value-of select="if (@nazov != '') then @nazov else @id"/>
            </span>
            <xsl:text>] </xsl:text>
            <xsl:apply-templates select="znenie">
               <xsl:with-param name="stat_otazka" select="$stat_otazka"/>
            </xsl:apply-templates>
         </div>
         <xsl:if test="not(odpoved) and (vzor or klucove_slova/slovo)">
            <span class="ikona-title">
               <xsl:attribute name="title">
                  <xsl:if test="vzor">
                     <xsl:text>Vzor:</xsl:text>
                     <xsl:for-each select="vzor">
                        <xsl:text>&#10;</xsl:text>
                        <xsl:if test="position() gt 1"><xsl:text>---&#10;</xsl:text></xsl:if>
                        <xsl:value-of select="my:normalizuj-vzor(.)"/>
                     </xsl:for-each>
                  </xsl:if>
                  <xsl:if test="vzor and klucove_slova/slovo"><xsl:text>&#10;&#10;</xsl:text></xsl:if>
                  <xsl:if test="klucove_slova/slovo">
                     <xsl:text>Kľúčové slová: </xsl:text>
                     <xsl:value-of select="string-join(klucove_slova/slovo, ', ')"/>
                  </xsl:if>
               </xsl:attribute>
               <i class="bi bi-mortarboard"></i>
            </span>
         </xsl:if>
         <xsl:if test="not(odpoved) and napoveda[not(@pre)]">
            <span class="ikona-title">
               <xsl:attribute name="title">
                  <xsl:text>Nápoveda:&#10;</xsl:text>
                  <xsl:value-of select="napoveda[not(@pre)]"/>
               </xsl:attribute>
               <i class="bi bi-lightbulb"/>
            </span>
         </xsl:if>
         <xsl:if test="$stat_otazka">
            <span class="ikona-title">
               <xsl:attribute name="title">
                  <xsl:if test="$stat_otazka/@spravne">
                     <xsl:value-of select="round($stat_otazka/@spravne)"/>
                     <xsl:text> / </xsl:text>
                     <xsl:value-of select="round($stat_otazka/@spravne) + round($stat_otazka/@nespravne)"/>
                     <xsl:text> (</xsl:text>
                     <xsl:value-of select="my:percent-text($stat_otazka/@percento)"/>
                     <xsl:text>%)</xsl:text>
                  </xsl:if>
                  <xsl:if test="not($stat_otazka/@spravne)">
                     <xsl:value-of select="my:percent-text($stat_otazka/@percento)"/>
                     <xsl:text>%</xsl:text>
                  </xsl:if>
               </xsl:attribute>
               <i class="bi bi-bar-chart"/>
            </span>
         </xsl:if>
         <xsl:if test="$stat_otazka/@vyber">
            <span class="ikona-title">
               <xsl:attribute name="title">
                  <xsl:value-of select="round($stat_otazka/@vyber)"/>
                  <xsl:text> (</xsl:text>
                  <xsl:value-of select="my:percent-text($stat_otazka/@vyber_kat_percento)"/>
                  <xsl:text>%)</xsl:text>
               </xsl:attribute>
               <i class="bi bi-bullseye"/>
            </span>
         </xsl:if>
         </div>
      </div>
      <xsl:if test="odpoved">
         <div class="flex-container-table-odpoved">
            <xsl:apply-templates select="odpoved[position() mod 2 = 1]" mode="row"/>
         </div>
      </xsl:if>
      <xsl:if test="tabulka">
         <div class="flex-container-table-odpoved">
            <div class="odpoved-siroka tabulka-obal">
               <xsl:apply-templates select="tabulka">
                  <xsl:with-param name="rezim" select="'riesenie'"/>
               </xsl:apply-templates>
            </div>
         </div>
      </xsl:if>
   </div>
</xsl:template>

<xsl:template match="znenie">
   <span>
      <xsl:apply-templates select="node()[not(self::obrazok)]"/>
      <xsl:if test="../@body and ../@body != 0"> (<xsl:value-of select="my:body-text(../@body)"/>b)</xsl:if>
      <xsl:if test="not(../@body) and ../../@body and ../../@body != 0"> (<xsl:value-of select="my:body-text(../../@body)"/>b)</xsl:if>
      <xsl:if test="not(../@body) and not(../../@body)"> (1b)</xsl:if>
      <xsl:apply-templates select="obrazok"/>
   </span>
</xsl:template>

<xsl:template match="odpoved" mode="row">
   <xsl:apply-templates select="self::*|following-sibling::odpoved[position() &lt; 2]"/>
</xsl:template>

<xsl:template match="odpoved">
   <div>
      <span class="odp-riadok">
         <span class="bold">
            <xsl:if test="@spravna = 1">
               <xsl:attribute name="class">bold bg-success</xsl:attribute>
            </xsl:if>
            <xsl:number count="odpoved" format="a)"/>
         </span>
         <xsl:text> </xsl:text>
         <span class="odp-telo"><xsl:apply-templates/></span>
      </span>
      <xsl:if test="@spravna = 1">
         <xsl:variable name="klic" select="@napoveda_key"/>
         <xsl:if test="(@napoveda_key and ../napoveda[@pre = $klic]) or ../napoveda[not(@pre)]">
            <span class="ikona-title">
               <xsl:attribute name="title">
                  <xsl:text>Nápoveda:&#10;</xsl:text>
                  <xsl:if test="@napoveda_key and ../napoveda[@pre = $klic]">
                     <xsl:value-of select="../napoveda[@pre = $klic]"/>
                  </xsl:if>
                  <xsl:if test="../napoveda[not(@pre)]">
                     <xsl:if test="@napoveda_key and ../napoveda[@pre = $klic]"><xsl:text>&#10;</xsl:text></xsl:if>
                     <xsl:value-of select="../napoveda[not(@pre)]"/>
                  </xsl:if>
               </xsl:attribute>
               <i class="bi bi-lightbulb"/>
            </span>
         </xsl:if>
      </xsl:if>
   </div>
</xsl:template>

<xsl:template match="ref">
   <xsl:variable name="ref_id" select="@id"/>
   <xsl:variable name="otazka" select="//otazka[@id = $ref_id]"/>
   <xsl:choose>
      <xsl:when test="$otazka">
         <span class="text-muted">[(<xsl:value-of select="$otazka/../@id"/>) <xsl:value-of select="$ref_id"/>]</span>
      </xsl:when>
      <xsl:otherwise>
         <span class="text-muted">[(<xsl:value-of select="$ref_id"/>)]</span>
      </xsl:otherwise>
   </xsl:choose>
</xsl:template>

<xsl:template match="placeholder | alter | table">
   <xsl:variable name="prefor"><xsl:copy-of copy-namespaces="no" select="."/></xsl:variable>
   <xsl:value-of select="serialize($prefor)"/>
</xsl:template>


</xsl:stylesheet>
