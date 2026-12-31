unit uI18nMergeAlign;

{ FastMerge: blocos da ajuda (F1) sobre o alinhamento e a selecao, e os textos da selecao no menu,
  nos 30 idiomas. }

interface

uses
  uI18nFileFormat;

procedure AddMergeAlignTexts(const APut: TFFmtPut);

implementation

uses
  uI18n;

procedure AddMergeAlignTexts(const APut: TFFmtPut);

  procedure Put(ALang: TAppLanguage; const ATitle, ALine1, ALine2, AGoFirst, ADeselect, ASelHelp: string);
  begin
    APut(ALang, 'FF_HELP.RecentFeaturesBlock17', ATitle + ' (v3.0.5.304)'#13#10 +
      StringOfChar('-', 63) + #13#10'  ' + ALine1 + #13#10'  ' + ALine2 + #13#10);
    APut(ALang, 'FMx.GoFirst', AGoFirst);
    APut(ALang, 'FMx.Deselect', ADeselect);
    // {Options}: trocado pelo nome do menu ao montar a ajuda.
    APut(ALang, 'FF_HELP.RecentFeaturesBlock18', ATitle + ' (v3.0.5.305)'#13#10 +
      StringOfChar('-', 63) + #13#10'  ' + ASelHelp + #13#10'  FastMerge > {Options} > ' + AGoFirst +
      '.'#13#10'  Ctrl+D: ' + ADeselect + '.'#13#10);
  end;

begin
  Put(alEnglish, 'RECENT UPDATES',
    'FastMerge shows the differences in the same places as WinMerge, also among repeated lines.',
    'In long codes without spaces, one highlight goes from the first to the last changed character.',
    'Go to the first difference after comparing', 'Clear selection',
    'FastMerge opens with nothing selected: every difference is yellow until you click or navigate.');
  Put(alPortuguese, 'ATUALIZAÇÕES RECENTES',
    'O FastMerge mostra as diferenças nos mesmos lugares que o WinMerge, também entre linhas repetidas.',
    'Em códigos longos sem espaços, um só destaque vai do primeiro ao último caractere alterado.',
    'Ir para a primeira diferença ao comparar', 'Limpar seleção',
    'O FastMerge abre sem nada selecionado: todas as diferenças ficam em amarelo até você clicar ou navegar.');
  Put(alPortuguesePT, 'ATUALIZAÇÕES RECENTES',
    'O FastMerge mostra as diferenças nos mesmos locais que o WinMerge, também entre linhas repetidas.',
    'Em códigos longos sem espaços, um único destaque vai do primeiro ao último carácter alterado.',
    'Ir para a primeira diferença ao comparar', 'Limpar seleção',
    'O FastMerge abre sem nada selecionado: todas as diferenças ficam a amarelo até clicar ou navegar.');
  Put(alSpanish, 'ACTUALIZACIONES RECIENTES',
    'FastMerge muestra las diferencias en los mismos lugares que WinMerge, también entre líneas repetidas.',
    'En códigos largos sin espacios, un solo resaltado va del primer al último carácter cambiado.',
    'Ir a la primera diferencia al comparar', 'Quitar la selección',
    'FastMerge se abre sin nada seleccionado: todas las diferencias están en amarillo hasta que haga clic o navegue.');
  Put(alFrench, 'MISES À JOUR RÉCENTES',
    'FastMerge affiche les différences aux mêmes endroits que WinMerge, même entre des lignes répétées.',
    'Dans les longs codes sans espaces, une seule surbrillance va du premier au dernier caractère modifié.',
    'Aller à la première différence après la comparaison', 'Effacer la sélection',
    'FastMerge s''ouvre sans rien sélectionner : toutes les différences restent en jaune jusqu''à un clic ou un déplacement.');
  Put(alGerman, 'AKTUELLE UPDATES',
    'FastMerge zeigt die Unterschiede an denselben Stellen wie WinMerge, auch zwischen wiederholten Zeilen.',
    'In langen Codes ohne Leerzeichen reicht eine Hervorhebung vom ersten bis zum letzten geänderten Zeichen.',
    'Nach dem Vergleich zum ersten Unterschied gehen', 'Auswahl aufheben',
    'FastMerge öffnet ohne Auswahl: Alle Unterschiede sind gelb, bis Sie klicken oder navigieren.');
  Put(alItalian, 'AGGIORNAMENTI RECENTI',
    'FastMerge mostra le differenze negli stessi punti di WinMerge, anche tra righe ripetute.',
    'Nei codici lunghi senza spazi, un''unica evidenziazione va dal primo all''ultimo carattere modificato.',
    'Vai alla prima differenza dopo il confronto', 'Annulla selezione',
    'FastMerge si apre senza selezione: tutte le differenze sono in giallo finché non si fa clic o si naviga.');
  Put(alPolish, 'OSTATNIE AKTUALIZACJE',
    'FastMerge pokazuje różnice w tych samych miejscach co WinMerge, także między powtarzającymi się wierszami.',
    'W długich kodach bez spacji jedno wyróżnienie obejmuje znaki od pierwszego do ostatniego zmienionego.',
    'Przejdź do pierwszej różnicy po porównaniu', 'Usuń zaznaczenie',
    'FastMerge otwiera się bez zaznaczenia: wszystkie różnice są żółte, dopóki nie klikniesz lub nie przejdziesz dalej.');
  Put(alRomanian, 'ACTUALIZĂRI RECENTE',
    'FastMerge arată diferențele în aceleași locuri ca WinMerge, inclusiv între linii repetate.',
    'În codurile lungi fără spații, o singură evidențiere merge de la primul la ultimul caracter modificat.',
    'Mergi la prima diferență după comparare', 'Anulează selecția',
    'FastMerge se deschide fără nimic selectat: toate diferențele sunt galbene până când faceți clic sau navigați.');
  Put(alHungarian, 'FRISSÍTÉSEK',
    'A FastMerge ugyanott mutatja az eltéréseket, ahol a WinMerge, ismétlődő sorok között is.',
    'Hosszú, szóköz nélküli kódokban egyetlen kiemelés tart az első módosított karaktertől az utolsóig.',
    'Ugrás az első eltérésre összehasonlítás után', 'Kijelölés törlése',
    'A FastMerge kijelölés nélkül nyílik meg: minden eltérés sárga, amíg nem kattint vagy lép tovább.');
  Put(alCzech, 'NOVÉ AKTUALIZACE',
    'FastMerge zobrazuje rozdíly na stejných místech jako WinMerge, i mezi opakovanými řádky.',
    'V dlouhých kódech bez mezer sahá jedno zvýraznění od prvního po poslední změněný znak.',
    'Po porovnání přejít na první rozdíl', 'Zrušit výběr',
    'FastMerge se otevře bez výběru: všechny rozdíly jsou žluté, dokud nekliknete nebo nepřejdete dál.');
  Put(alJapanese, '最近の更新',
    'FastMerge は、同じ行が繰り返される場所でも、WinMerge と同じ位置に差分を表示します。',
    '空白のない長いコードでは、最初に変わった文字から最後に変わった文字までを一つの強調で示します。',
    '比較後に最初の差分へ移動', '選択を解除',
    'FastMerge は何も選択せずに開きます。クリックまたは移動するまで、差分はすべて黄色で表示されます。');
  Put(alChineseSimplified, '近期更新',
    'FastMerge 显示差异的位置与 WinMerge 相同，在重复行之间也是如此。',
    '在没有空格的长代码中，一个高亮区域从第一个更改的字符延伸到最后一个。',
    '比较后转到第一处差异', '取消选择',
    'FastMerge 打开时不选中任何内容：在单击或导航之前，所有差异均为黄色。');
  Put(alChineseTraditional, '近期更新',
    'FastMerge 顯示差異的位置與 WinMerge 相同，在重複行之間也是如此。',
    '在沒有空格的長代碼中，一個醒目標示從第一個變更的字元延伸到最後一個。',
    '比較後移至第一處差異', '取消選取',
    'FastMerge 開啟時不選取任何內容：在按一下或導覽之前，所有差異均為黃色。');
  Put(alArabic, 'التحديثات الأخيرة',
    'يعرض FastMerge الاختلافات في المواضع نفسها التي يعرضها WinMerge، حتى بين الأسطر المكررة.',
    'في الرموز الطويلة بلا مسافات، يمتد تمييز واحد من أول حرف تغيّر إلى آخر حرف تغيّر.',
    'الانتقال إلى أول اختلاف بعد المقارنة', 'إلغاء التحديد',
    'يفتح FastMerge دون تحديد أي شيء: تبقى كل الاختلافات باللون الأصفر حتى تنقر أو تتنقل.');
  Put(alHebrew, 'עדכונים אחרונים',
    'FastMerge מציג את ההבדלים באותם מקומות כמו WinMerge, גם בין שורות חוזרות.',
    'בקודים ארוכים ללא רווחים, הדגשה אחת נמשכת מהתו הראשון שהשתנה ועד האחרון.',
    'מעבר להבדל הראשון לאחר ההשוואה', 'ביטול הבחירה',
    'FastMerge נפתח ללא בחירה: כל ההבדלים בצהוב עד שלוחצים או מנווטים.');
  Put(alHindi, 'हाल के अपडेट',
    'FastMerge अंतर उन्हीं जगहों पर दिखाता है जहाँ WinMerge दिखाता है, दोहराई गई पंक्तियों के बीच भी।',
    'बिना रिक्त स्थान वाले लंबे कोड में, एक ही हाइलाइट पहले बदले वर्ण से आखिरी बदले वर्ण तक जाता है।',
    'तुलना के बाद पहले अंतर पर जाएँ', 'चयन हटाएँ',
    'FastMerge बिना किसी चयन के खुलता है: क्लिक या नेविगेट करने तक सभी अंतर पीले रहते हैं।');
  Put(alRussian, 'НЕДАВНИЕ ОБНОВЛЕНИЯ',
    'FastMerge показывает различия в тех же местах, что и WinMerge, в том числе среди повторяющихся строк.',
    'В длинных кодах без пробелов одно выделение идёт от первого до последнего изменённого символа.',
    'Переходить к первому различию после сравнения', 'Снять выделение',
    'FastMerge открывается без выделения: все различия жёлтые, пока вы не щёлкнете или не перейдёте к одному из них.');
  Put(alKorean, '최근 업데이트',
    'FastMerge는 반복되는 줄 사이에서도 WinMerge와 같은 위치에 차이를 표시합니다.',
    '공백이 없는 긴 코드에서는 처음 바뀐 문자부터 마지막으로 바뀐 문자까지 하나로 강조됩니다.',
    '비교 후 첫 번째 차이로 이동', '선택 해제',
    'FastMerge는 아무것도 선택하지 않은 상태로 열립니다. 클릭하거나 이동할 때까지 모든 차이가 노란색입니다.');
  Put(alDutch, 'RECENTE UPDATES',
    'FastMerge toont de verschillen op dezelfde plaatsen als WinMerge, ook tussen herhaalde regels.',
    'In lange codes zonder spaties loopt één markering van het eerste tot het laatste gewijzigde teken.',
    'Na het vergelijken naar het eerste verschil gaan', 'Selectie opheffen',
    'FastMerge opent zonder selectie: alle verschillen zijn geel totdat u klikt of navigeert.');
  Put(alTurkish, 'SON GÜNCELLEMELER',
    'FastMerge, farkları yinelenen satırlar arasında da WinMerge ile aynı yerlerde gösterir.',
    'Boşluksuz uzun kodlarda tek bir vurgu, değişen ilk karakterden değişen son karaktere kadar uzanır.',
    'Karşılaştırmadan sonra ilk farka git', 'Seçimi kaldır',
    'FastMerge hiçbir şey seçilmeden açılır: tıklayana veya gezinene kadar tüm farklar sarıdır.');
  Put(alUkrainian, 'ОСТАННІ ОНОВЛЕННЯ',
    'FastMerge показує відмінності в тих самих місцях, що й WinMerge, зокрема серед повторюваних рядків.',
    'У довгих кодах без пробілів одне виділення йде від першого до останнього зміненого символу.',
    'Переходити до першої відмінності після порівняння', 'Зняти виділення',
    'FastMerge відкривається без виділення: усі відмінності жовті, доки ви не клацнете або не перейдете до однієї з них.');
  Put(alThai, 'อัปเดตล่าสุด',
    'FastMerge แสดงความแตกต่างในตำแหน่งเดียวกับ WinMerge รวมถึงระหว่างบรรทัดที่ซ้ำกัน',
    'ในรหัสยาวที่ไม่มีช่องว่าง จะมีแถบเน้นเดียวตั้งแต่อักขระแรกถึงอักขระสุดท้ายที่เปลี่ยน',
    'ไปยังความแตกต่างแรกหลังเปรียบเทียบ', 'ล้างการเลือก',
    'FastMerge เปิดโดยไม่มีการเลือก ความแตกต่างทั้งหมดเป็นสีเหลืองจนกว่าคุณจะคลิกหรือเลื่อนไป');
  Put(alGreek, 'ΠΡΟΣΦΑΤΕΣ ΕΝΗΜΕΡΩΣΕΙΣ',
    'Το FastMerge δείχνει τις διαφορές στα ίδια σημεία με το WinMerge, ακόμη και ανάμεσα σε επαναλαμβανόμενες γραμμές.',
    'Σε μεγάλους κωδικούς χωρίς κενά, μία επισήμανση εκτείνεται από τον πρώτο έως τον τελευταίο αλλαγμένο χαρακτήρα.',
    'Μετάβαση στην πρώτη διαφορά μετά τη σύγκριση', 'Αναίρεση επιλογής',
    'Το FastMerge ανοίγει χωρίς επιλογή: όλες οι διαφορές είναι κίτρινες μέχρι να κάνετε κλικ ή να πλοηγηθείτε.');
  Put(alNorwegian, 'NYLIGE OPPDATERINGER',
    'FastMerge viser forskjellene på de samme stedene som WinMerge, også mellom gjentatte linjer.',
    'I lange koder uten mellomrom går én utheving fra det første til det siste endrede tegnet.',
    'Gå til første forskjell etter sammenligning', 'Fjern merking',
    'FastMerge åpner uten noe merket: alle forskjeller er gule til du klikker eller navigerer.');
  Put(alSwedish, 'SENASTE UPPDATERINGAR',
    'FastMerge visar skillnaderna på samma ställen som WinMerge, även mellan upprepade rader.',
    'I långa koder utan mellanslag går en markering från det första till det sista ändrade tecknet.',
    'Gå till första skillnaden efter jämförelsen', 'Avmarkera',
    'FastMerge öppnas utan markering: alla skillnader är gula tills du klickar eller navigerar.');
  Put(alDanish, 'SENESTE OPDATERINGER',
    'FastMerge viser forskellene de samme steder som WinMerge, også mellem gentagne linjer.',
    'I lange koder uden mellemrum går én fremhævning fra det første til det sidste ændrede tegn.',
    'Gå til første forskel efter sammenligning', 'Ophæv markering',
    'FastMerge åbner uden noget markeret: alle forskelle er gule, indtil du klikker eller navigerer.');
  Put(alIcelandic, 'NÝLEGAR UPPFÆRSLUR',
    'FastMerge sýnir mismuninn á sömu stöðum og WinMerge, einnig á milli endurtekinna lína.',
    'Í löngum kóðum án bila nær ein auðkenning frá fyrsta til síðasta breytta stafs.',
    'Fara í fyrsta mismun eftir samanburð', 'Hreinsa val',
    'FastMerge opnast án þess að neitt sé valið: allur mismunur er gulur þar til þú smellir eða flettir.');
  Put(alFinnish, 'VIIMEISIMMÄT PÄIVITYKSET',
    'FastMerge näyttää erot samoissa kohdissa kuin WinMerge, myös toistuvien rivien välissä.',
    'Pitkissä koodeissa ilman välilyöntejä yksi korostus ulottuu ensimmäisestä viimeiseen muuttuneeseen merkkiin.',
    'Siirry ensimmäiseen eroon vertailun jälkeen', 'Poista valinta',
    'FastMerge avautuu ilman valintaa: kaikki erot ovat keltaisia, kunnes napsautat tai siirryt.');
  Put(alVietnamese, 'CẬP NHẬT GẦN ĐÂY',
    'FastMerge hiển thị các khác biệt ở cùng vị trí như WinMerge, kể cả giữa các dòng lặp lại.',
    'Trong mã dài không có dấu cách, một vùng tô sáng kéo dài từ ký tự thay đổi đầu tiên đến ký tự cuối cùng.',
    'Đến khác biệt đầu tiên sau khi so sánh', 'Bỏ chọn',
    'FastMerge mở ra mà không chọn gì: mọi khác biệt đều có màu vàng cho đến khi bạn nhấp hoặc di chuyển.');
end;

end.
