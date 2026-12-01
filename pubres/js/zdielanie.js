//Zdielanie vysledku testu ako obrazka: nakresli zeleny obdlznik s textom zo stranky (bez kluca a mena) a posle ho do
//systemoveho zdielania; kde to prehliadac nevie, skopiruje obrazok do schranky, v krajnom pripade ho stiahne.
document.addEventListener('DOMContentLoaded', () => {
   const tlacidlo = document.getElementById('zdielat');
   if (!tlacidlo) return;
   const sprava = document.getElementById('zdielanieSprava');

   //rozmery ako obdlznik na stranke (v CSS px), len uzsi; MIERKA zvysuje rozlisenie, aby text po zvacseni nebol rozmazany
   const SIRKA = 600;
   const MIERKA = 2;
   const OKRAJ = 16;
   const MEDZERA = 16;
   const RIADOK = 24;
   const PISMO = '16px "Liberation Serif", "Times New Roman", serif';

   //rozdeli text na riadky, ktore sa zmestia do danej sirky; pridlhe slovo sa rozdeli po znakoch
   function zalom(ctx, text, sirka) {
      const riadky = [];
      let riadok = '';
      for (const slovo of text.split(/\s+/)) {
         let skuska = riadok ? riadok + ' ' + slovo : slovo;
         if (riadok && ctx.measureText(skuska).width > sirka) {
            riadky.push(riadok);
            skuska = slovo;
         }
         while (skuska.length > 1 && ctx.measureText(skuska).width > sirka) {
            let n = skuska.length - 1;
            while (n > 1 && ctx.measureText(skuska.slice(0, n)).width > sirka) n--;
            riadky.push(skuska.slice(0, n));
            skuska = skuska.slice(n);
         }
         riadok = skuska;
      }
      riadky.push(riadok);
      return riadky;
   }

   //riadok vysledku sa sklada z obycajnych a tucnych (strong) casti, na obrazku sa musia rozlisit rovnako
   function castiRiadku(ctx, prvok) {
      return Array.from(prvok.childNodes, uzol => {
         const text = uzol.textContent.replace(/\s+/g, ' ');
         const pismo = (uzol.nodeName === 'STRONG' ? 'bold ' : '') + PISMO;
         ctx.font = pismo;
         return { text, pismo, sirka: ctx.measureText(text).width };
      });
   }

   function nakresli() {
      const platno = document.createElement('canvas');
      const ctx = platno.getContext('2d');
      const vysledky = Array.from(document.querySelectorAll('.vysledok-riadok'), prvok => castiRiadku(ctx, prvok));
      const sirkaRiadku = casti => casti.reduce((sucet, cast) => sucet + cast.sirka, 0);
      //ako na stranke: vysledok v strede, predmet a kapitola v stlpci nalavo od neho
      const sirkaStlpca = (SIRKA - Math.max(...vysledky.map(sirkaRiadku))) / 2 - OKRAJ - MEDZERA;
      ctx.font = PISMO;
      const predmet = ['vysledokPredmet', 'vysledokKapitola']
         .flatMap(id => zalom(ctx, document.getElementById(id).textContent.trim(), sirkaStlpca));
      const vyska = 2 * OKRAJ + Math.max(predmet.length, vysledky.length) * RIADOK;
      platno.width = SIRKA * MIERKA;
      platno.height = vyska * MIERKA;
      //zmena rozmerov platna vynuluje nastavenia, preto az teraz
      ctx.scale(MIERKA, MIERKA);
      const styl = getComputedStyle(tlacidlo.closest('.vysledok'));
      ctx.fillStyle = styl.backgroundColor;
      ctx.fillRect(0, 0, SIRKA, vyska);
      ctx.strokeStyle = styl.borderTopColor;
      ctx.lineWidth = 1;
      ctx.strokeRect(0.5, 0.5, SIRKA - 1, vyska - 1);
      ctx.fillStyle = styl.color;
      ctx.textBaseline = 'middle';
      const stredRiadku = i => OKRAJ + (i + 0.5) * RIADOK;
      ctx.font = PISMO;
      predmet.forEach((riadok, i) => ctx.fillText(riadok, OKRAJ, stredRiadku(i)));
      vysledky.forEach((casti, i) => {
         let x = (SIRKA - sirkaRiadku(casti)) / 2;
         for (const cast of casti) {
            ctx.font = cast.pismo;
            ctx.fillText(cast.text, x, stredRiadku(i));
            x += cast.sirka;
         }
      });
      return new Promise((hotovo, chyba) => platno.toBlob(blob => blob ? hotovo(blob) : chyba(new Error('toBlob')), 'image/png'));
   }

   function stiahni(blob) {
      const odkaz = document.createElement('a');
      odkaz.href = URL.createObjectURL(blob);
      odkaz.download = 'vysledok.png';
      odkaz.click();
      setTimeout(() => URL.revokeObjectURL(odkaz.href), 1000);
   }

   async function zdielaj() {
      const blob = await nakresli();
      const subor = new File([blob], 'vysledok.png', { type: 'image/png' });
      if (navigator.canShare?.({ files: [subor] })) {
         try {
            await navigator.share({ files: [subor] });
            return '';
         } catch (e) {
            if (e.name === 'AbortError') return '';  //pouzivatel zdielanie zavrel
         }
      }
      try {
         await navigator.clipboard.write([new ClipboardItem({ 'image/png': blob })]);
         return 'Obrázok je v schránke, do príspevku na Facebooku ho vložte cez Ctrl+V.';
      } catch (e) {
         stiahni(blob);
         return 'Obrázok sa stiahol ako vysledok.png, priložte ho k príspevku.';
      }
   }

   tlacidlo.addEventListener('click', async () => {
      tlacidlo.disabled = true;
      sprava.textContent = '';
      try {
         sprava.textContent = await zdielaj();
      } catch (e) {
         sprava.textContent = 'Obrázok sa nepodarilo vytvoriť.';
      } finally {
         tlacidlo.disabled = false;
      }
   });
});
