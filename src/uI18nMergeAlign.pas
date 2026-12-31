unit uI18nMergeAlign;

{ Bloco da ajuda (F1) sobre o alinhamento do FastMerge, nos 30 idiomas. }

interface

uses
  uI18nFileFormat;

procedure AddMergeAlignTexts(const APut: TFFmtPut);

implementation

uses
  uI18n;

procedure AddMergeAlignTexts(const APut: TFFmtPut);

  procedure Put(ALang: TAppLanguage; const ATitle, ALine1, ALine2: string);
  begin
    APut(ALang, 'FF_HELP.RecentFeaturesBlock17', ATitle + ' (v3.0.5.304)'#13#10 +
      StringOfChar('-', 63) + #13#10'  ' + ALine1 + #13#10'  ' + ALine2 + #13#10);
  end;

begin
  Put(alEnglish, 'RECENT UPDATES',
    'FastMerge shows the differences in the same places as WinMerge, also among repeated lines.',
    'In long codes without spaces, one highlight goes from the first to the last changed character.');
  Put(alPortuguese, 'ATUALIZAÇÕES RECENTES',
    'O FastMerge mostra as diferenças nos mesmos lugares que o WinMerge, também entre linhas repetidas.',
    'Em códigos longos sem espaços, um só destaque vai do primeiro ao último caractere alterado.');
  Put(alPortuguesePT, 'ATUALIZAÇÕES RECENTES',
    'O FastMerge mostra as diferenças nos mesmos locais que o WinMerge, também entre linhas repetidas.',
    'Em códigos longos sem espaços, um único destaque vai do primeiro ao último carácter alterado.');
  Put(alSpanish, 'ACTUALIZACIONES RECIENTES',
    'FastMerge muestra las diferencias en los mismos lugares que WinMerge, también entre líneas repetidas.',
    'En códigos largos sin espacios, un solo resaltado va del primer al último carácter cambiado.');
  Put(alFrench, 'MISES À JOUR RÉCENTES',
    'FastMerge affiche les différences aux mêmes endroits que WinMerge, même entre des lignes répétées.',
    'Dans les longs codes sans espaces, une seule surbrillance va du premier au dernier caractère modifié.');
  Put(alGerman, 'AKTUELLE UPDATES',
    'FastMerge zeigt die Unterschiede an denselben Stellen wie WinMerge, auch zwischen wiederholten Zeilen.',
    'In langen Codes ohne Leerzeichen reicht eine Hervorhebung vom ersten bis zum letzten geänderten Zeichen.');
  Put(alItalian, 'AGGIORNAMENTI RECENTI',
    'FastMerge mostra le differenze negli stessi punti di WinMerge, anche tra righe ripetute.',
    'Nei codici lunghi senza spazi, un''unica evidenziazione va dal primo all''ultimo carattere modificato.');
  Put(alPolish, 'OSTATNIE AKTUALIZACJE',
    'FastMerge pokazuje różnice w tych samych miejscach co WinMerge, także między powtarzającymi się wierszami.',
    'W długich kodach bez spacji jedno wyróżnienie obejmuje znaki od pierwszego do ostatniego zmienionego.');
  Put(alRomanian, 'ACTUALIZĂRI RECENTE',
    'FastMerge arată diferențele în aceleași locuri ca WinMerge, inclusiv între linii repetate.',
    'În codurile lungi fără spații, o singură evidențiere merge de la primul la ultimul caracter modificat.');
  Put(alHungarian, 'FRISSÍTÉSEK',
    'A FastMerge ugyanott mutatja az eltéréseket, ahol a WinMerge, ismétlődő sorok között is.',
    'Hosszú, szóköz nélküli kódokban egyetlen kiemelés tart az első módosított karaktertől az utolsóig.');
  Put(alCzech, 'NOVÉ AKTUALIZACE',
    'FastMerge zobrazuje rozdíly na stejných místech jako WinMerge, i mezi opakovanými řádky.',
    'V dlouhých kódech bez mezer sahá jedno zvýraznění od prvního po poslední změněný znak.');
  Put(alJapanese, '最近の更新',
    'FastMerge は、同じ行が繰り返される場所でも、WinMerge と同じ位置に差分を表示します。',
    '空白のない長いコードでは、最初に変わった文字から最後に変わった文字までを一つの強調で示します。');
  Put(alChineseSimplified, '近期更新',
    'FastMerge 显示差异的位置与 WinMerge 相同，在重复行之间也是如此。',
    '在没有空格的长代码中，一个高亮区域从第一个更改的字符延伸到最后一个。');
  Put(alChineseTraditional, '近期更新',
    'FastMerge 顯示差異的位置與 WinMerge 相同，在重複行之間也是如此。',
    '在沒有空格的長代碼中，一個醒目標示從第一個變更的字元延伸到最後一個。');
  Put(alArabic, 'التحديثات الأخيرة',
    'يعرض FastMerge الاختلافات في المواضع نفسها التي يعرضها WinMerge، حتى بين الأسطر المكررة.',
    'في الرموز الطويلة بلا مسافات، يمتد تمييز واحد من أول حرف تغيّر إلى آخر حرف تغيّر.');
  Put(alHebrew, 'עדכונים אחרונים',
    'FastMerge מציג את ההבדלים באותם מקומות כמו WinMerge, גם בין שורות חוזרות.',
    'בקודים ארוכים ללא רווחים, הדגשה אחת נמשכת מהתו הראשון שהשתנה ועד האחרון.');
  Put(alHindi, 'हाल के अपडेट',
    'FastMerge अंतर उन्हीं जगहों पर दिखाता है जहाँ WinMerge दिखाता है, दोहराई गई पंक्तियों के बीच भी।',
    'बिना रिक्त स्थान वाले लंबे कोड में, एक ही हाइलाइट पहले बदले वर्ण से आखिरी बदले वर्ण तक जाता है।');
  Put(alRussian, 'НЕДАВНИЕ ОБНОВЛЕНИЯ',
    'FastMerge показывает различия в тех же местах, что и WinMerge, в том числе среди повторяющихся строк.',
    'В длинных кодах без пробелов одно выделение идёт от первого до последнего изменённого символа.');
  Put(alKorean, '최근 업데이트',
    'FastMerge는 반복되는 줄 사이에서도 WinMerge와 같은 위치에 차이를 표시합니다.',
    '공백이 없는 긴 코드에서는 처음 바뀐 문자부터 마지막으로 바뀐 문자까지 하나로 강조됩니다.');
  Put(alDutch, 'RECENTE UPDATES',
    'FastMerge toont de verschillen op dezelfde plaatsen als WinMerge, ook tussen herhaalde regels.',
    'In lange codes zonder spaties loopt één markering van het eerste tot het laatste gewijzigde teken.');
  Put(alTurkish, 'SON GÜNCELLEMELER',
    'FastMerge, farkları yinelenen satırlar arasında da WinMerge ile aynı yerlerde gösterir.',
    'Boşluksuz uzun kodlarda tek bir vurgu, değişen ilk karakterden değişen son karaktere kadar uzanır.');
  Put(alUkrainian, 'ОСТАННІ ОНОВЛЕННЯ',
    'FastMerge показує відмінності в тих самих місцях, що й WinMerge, зокрема серед повторюваних рядків.',
    'У довгих кодах без пробілів одне виділення йде від першого до останнього зміненого символу.');
  Put(alThai, 'อัปเดตล่าสุด',
    'FastMerge แสดงความแตกต่างในตำแหน่งเดียวกับ WinMerge รวมถึงระหว่างบรรทัดที่ซ้ำกัน',
    'ในรหัสยาวที่ไม่มีช่องว่าง จะมีแถบเน้นเดียวตั้งแต่อักขระแรกถึงอักขระสุดท้ายที่เปลี่ยน');
  Put(alGreek, 'ΠΡΟΣΦΑΤΕΣ ΕΝΗΜΕΡΩΣΕΙΣ',
    'Το FastMerge δείχνει τις διαφορές στα ίδια σημεία με το WinMerge, ακόμη και ανάμεσα σε επαναλαμβανόμενες γραμμές.',
    'Σε μεγάλους κωδικούς χωρίς κενά, μία επισήμανση εκτείνεται από τον πρώτο έως τον τελευταίο αλλαγμένο χαρακτήρα.');
  Put(alNorwegian, 'NYLIGE OPPDATERINGER',
    'FastMerge viser forskjellene på de samme stedene som WinMerge, også mellom gjentatte linjer.',
    'I lange koder uten mellomrom går én utheving fra det første til det siste endrede tegnet.');
  Put(alSwedish, 'SENASTE UPPDATERINGAR',
    'FastMerge visar skillnaderna på samma ställen som WinMerge, även mellan upprepade rader.',
    'I långa koder utan mellanslag går en markering från det första till det sista ändrade tecknet.');
  Put(alDanish, 'SENESTE OPDATERINGER',
    'FastMerge viser forskellene de samme steder som WinMerge, også mellem gentagne linjer.',
    'I lange koder uden mellemrum går én fremhævning fra det første til det sidste ændrede tegn.');
  Put(alIcelandic, 'NÝLEGAR UPPFÆRSLUR',
    'FastMerge sýnir mismuninn á sömu stöðum og WinMerge, einnig á milli endurtekinna lína.',
    'Í löngum kóðum án bila nær ein auðkenning frá fyrsta til síðasta breytta stafs.');
  Put(alFinnish, 'VIIMEISIMMÄT PÄIVITYKSET',
    'FastMerge näyttää erot samoissa kohdissa kuin WinMerge, myös toistuvien rivien välissä.',
    'Pitkissä koodeissa ilman välilyöntejä yksi korostus ulottuu ensimmäisestä viimeiseen muuttuneeseen merkkiin.');
  Put(alVietnamese, 'CẬP NHẬT GẦN ĐÂY',
    'FastMerge hiển thị các khác biệt ở cùng vị trí như WinMerge, kể cả giữa các dòng lặp lại.',
    'Trong mã dài không có dấu cách, một vùng tô sáng kéo dài từ ký tự thay đổi đầu tiên đến ký tự cuối cùng.');
end;

end.
