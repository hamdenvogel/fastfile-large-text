unit uI18nMergeAlign;

{ FastMerge: blocos da ajuda (F1) das ultimas versoes e os textos da selecao, da barra e da marca [Modificado],
  nos 30 idiomas. }

interface

uses
  uI18nFileFormat;

procedure AddMergeAlignTexts(const APut: TFFmtPut);

implementation

uses
  System.SysUtils, uI18n;

procedure AddMergeAlignTexts(const APut: TFFmtPut);
var
  Titles: array[TAppLanguage] of string;

  procedure PutBar(ALang: TAppLanguage; const APrev, ANext, ACopyMore, ACopyMoreHint, ANavHint, AModified,
    AModifiedHint, APick, ABarHelp, AModHelp: string);
  begin
    APut(ALang, 'FMx.Prev', APrev);
    APut(ALang, 'FMx.Next', ANext);
    APut(ALang, 'FMx.CopyMore', ACopyMore);
    APut(ALang, 'FMx.CopyMoreHint', ACopyMoreHint);
    APut(ALang, 'FMx.NavHint', ANavHint);
    APut(ALang, 'FMx.Modified', AModified);
    APut(ALang, 'FMx.ModifiedHint: %s', AModifiedHint);
    APut(ALang, 'FMx.PickDiff', APick);
    APut(ALang, 'FF_HELP.RecentFeaturesBlock19', Titles[ALang] + ' (v3.0.5.306)'#13#10 +
      StringOfChar('-', 63) + #13#10'  ' + ABarHelp + #13#10'  ' +
      StringReplace(AModHelp, '{M}', AModified, []) + #13#10);
  end;

  procedure Put(ALang: TAppLanguage; const ATitle, ALine1, ALine2, AGoFirst, ADeselect, ASelHelp: string);
  begin
    Titles[ALang] := ATitle;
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
  { A barra e a marca [Modificado]. }
  PutBar(alEnglish,
    'Previous', 'Next', 'Copy more',
    'Copy and go to the next, copy only the selected lines or copy everything',
    'Go to the first or the last difference',
    'Modified', 'Changes not saved to disk yet: %s',
    'Click a difference first, or use Next',
    'FastMerge: the buttons now have text, and the bottom line explains the button under the mouse.',
    '[{M}] above a file: that side has changes not saved yet.');
  PutBar(alPortuguese,
    'Anterior', 'Próxima', 'Copiar mais',
    'Copiar e ir para a próxima, copiar só as linhas selecionadas ou copiar tudo',
    'Ir para a primeira ou a última diferença',
    'Modificado', 'Alterações ainda não gravadas no disco: %s',
    'Clique primeiro em uma diferença ou use Próxima',
    'FastMerge: os botões agora têm texto, e a linha de baixo explica o botão que está sob o mouse.',
    '[{M}] acima de um arquivo: aquele lado tem alterações ainda não salvas.');
  PutBar(alPortuguesePT,
    'Anterior', 'Seguinte', 'Copiar mais',
    'Copiar e ir para a seguinte, copiar só as linhas selecionadas ou copiar tudo',
    'Ir para a primeira ou a última diferença',
    'Modificado', 'Alterações ainda não guardadas no disco: %s',
    'Clique primeiro numa diferença ou use Seguinte',
    'FastMerge: os botões têm agora texto, e a linha inferior explica o botão que está sob o rato.',
    '[{M}] acima de um ficheiro: esse lado tem alterações ainda não guardadas.');
  PutBar(alSpanish,
    'Anterior', 'Siguiente', 'Copiar más',
    'Copiar e ir a la siguiente, copiar solo las líneas seleccionadas o copiar todo',
    'Ir a la primera o a la última diferencia',
    'Modificado', 'Cambios aún no guardados en el disco: %s',
    'Haga clic primero en una diferencia o use Siguiente',
    'FastMerge: los botones ahora tienen texto, y la línea inferior explica el botón que está bajo el ratón.',
    '[{M}] encima de un archivo: ese lado tiene cambios aún no guardados.');
  PutBar(alFrench,
    'Précédente', 'Suivante', 'Copier plus',
    'Copier et aller à la suivante, copier seulement les lignes sélectionnées ou tout copier',
    'Aller à la première ou à la dernière différence',
    'Modifié', 'Modifications pas encore enregistrées sur le disque : %s',
    'Cliquez d''abord sur une différence ou utilisez Suivante',
    'FastMerge : les boutons ont maintenant un texte, et la ligne du bas explique celui qui est sous la souris.',
    '[{M}] au-dessus d''un fichier : ce côté a des modifications pas encore enregistrées.');
  PutBar(alGerman,
    'Zurück', 'Weiter', 'Mehr kopieren',
    'Kopieren und zum nächsten gehen, nur die ausgewählten Zeilen oder alles kopieren',
    'Zum ersten oder letzten Unterschied gehen',
    'Geändert', 'Noch nicht auf dem Datenträger gespeicherte Änderungen: %s',
    'Klicken Sie zuerst auf einen Unterschied oder verwenden Sie Weiter',
    'FastMerge: Die Schaltflächen haben jetzt Text, und die untere Zeile erklärt die Schaltfläche unter der Maus.',
    '[{M}] über einer Datei: Diese Seite hat noch nicht gespeicherte Änderungen.');
  PutBar(alItalian,
    'Precedente', 'Successiva', 'Copia altro',
    'Copia e vai alla successiva, copia solo le righe selezionate o copia tutto',
    'Vai alla prima o all''ultima differenza',
    'Modificato', 'Modifiche non ancora salvate su disco: %s',
    'Fare prima clic su una differenza o usare Successiva',
    'FastMerge: i pulsanti ora hanno un testo, e la riga in basso spiega quello sotto il mouse.',
    '[{M}] sopra un file: quel lato ha modifiche non ancora salvate.');
  PutBar(alPolish,
    'Poprzednia', 'Następna', 'Kopiuj więcej',
    'Kopiuj i przejdź do następnej, kopiuj tylko zaznaczone wiersze lub kopiuj wszystko',
    'Przejdź do pierwszej lub ostatniej różnicy',
    'Zmodyfikowany', 'Zmiany jeszcze niezapisane na dysku: %s',
    'Najpierw kliknij różnicę lub użyj przycisku Następna',
    'FastMerge: przyciski mają teraz tekst, a dolny wiersz objaśnia przycisk pod kursorem myszy.',
    '[{M}] nad plikiem: ta strona ma jeszcze niezapisane zmiany.');
  PutBar(alRomanian,
    'Anterioara', 'Următoarea', 'Copiază mai mult',
    'Copiază și mergi la următoarea, copiază doar liniile selectate sau copiază tot',
    'Mergi la prima sau la ultima diferență',
    'Modificat', 'Modificări încă nesalvate pe disc: %s',
    'Faceți clic mai întâi pe o diferență sau folosiți Următoarea',
    'FastMerge: butoanele au acum text, iar linia de jos explică butonul de sub mouse.',
    '[{M}] deasupra unui fișier: acea parte are modificări încă nesalvate.');
  PutBar(alHungarian,
    'Előző', 'Következő', 'További másolás',
    'Másolás és ugrás a következőre, csak a kijelölt sorok másolása vagy minden másolása',
    'Ugrás az első vagy az utolsó eltérésre',
    'Módosítva', 'Lemezre még nem mentett módosítások: %s',
    'Először kattintson egy eltérésre, vagy használja a Következő gombot',
    'FastMerge: a gombokon már szöveg is van, az alsó sor pedig elmagyarázza az egér alatti gombot.',
    '[{M}] egy fájl felett: azon az oldalon még nem mentett módosítások vannak.');
  PutBar(alCzech,
    'Předchozí', 'Další', 'Kopírovat více',
    'Kopírovat a přejít na další, kopírovat jen vybrané řádky nebo kopírovat vše',
    'Přejít na první nebo poslední rozdíl',
    'Změněno', 'Změny dosud neuložené na disk: %s',
    'Nejprve klikněte na rozdíl nebo použijte Další',
    'FastMerge: tlačítka mají nyní text a spodní řádek vysvětluje tlačítko pod myší.',
    '[{M}] nad souborem: tato strana má dosud neuložené změny.');
  PutBar(alJapanese,
    '前へ', '次へ', 'その他のコピー',
    'コピーして次へ移動、選択した行だけをコピー、またはすべてをコピー',
    '最初または最後の差分へ移動',
    '変更あり', 'ディスクに未保存の変更: %s',
    '先に差分をクリックするか、「次へ」を使ってください',
    'FastMerge: ボタンに文字が付き、マウスを重ねたボタンの説明が下の行に表示されます。',
    'ファイルの上の [{M}]: その側に未保存の変更があります。');
  PutBar(alChineseSimplified,
    '上一处', '下一处', '更多复制',
    '复制并转到下一处、仅复制所选行或全部复制',
    '转到第一处或最后一处差异',
    '已修改', '尚未保存到磁盘的更改：%s',
    '请先单击一处差异，或使用“下一处”',
    'FastMerge：按钮现在带有文字，底部的行会说明鼠标所指的按钮。',
    '文件上方的 [{M}]：该侧有尚未保存的更改。');
  PutBar(alChineseTraditional,
    '上一處', '下一處', '更多複製',
    '複製並移至下一處、僅複製選取的行或全部複製',
    '移至第一處或最後一處差異',
    '已修改', '尚未儲存到磁碟的變更：%s',
    '請先按一下一處差異，或使用「下一處」',
    'FastMerge：按鈕現在帶有文字，底部的行會說明滑鼠所指的按鈕。',
    '檔案上方的 [{M}]：該側有尚未儲存的變更。');
  PutBar(alArabic,
    'السابق', 'التالي', 'نسخ المزيد',
    'النسخ والانتقال إلى التالي، أو نسخ الأسطر المحددة فقط، أو نسخ الكل',
    'الانتقال إلى أول اختلاف أو آخر اختلاف',
    'معدَّل', 'تغييرات لم تُحفظ على القرص بعد: %s',
    'انقر أولاً على اختلاف أو استخدم «التالي»',
    'FastMerge: أصبحت الأزرار تحمل نصًا، والسطر السفلي يشرح الزر الموجود تحت الماوس.',
    '[{M}] فوق ملف: في ذلك الجانب تغييرات لم تُحفظ بعد.');
  PutBar(alHebrew,
    'הקודם', 'הבא', 'העתקה נוספת',
    'העתקה ומעבר להבא, העתקת השורות שנבחרו בלבד או העתקת הכול',
    'מעבר להבדל הראשון או האחרון',
    'שונה', 'שינויים שטרם נשמרו בדיסק: %s',
    'יש ללחוץ תחילה על הבדל או להשתמש ב"הבא"',
    'FastMerge: לכפתורים יש כעת טקסט, והשורה התחתונה מסבירה את הכפתור שמתחת לעכבר.',
    '[{M}] מעל קובץ: באותו צד יש שינויים שטרם נשמרו.');
  PutBar(alHindi,
    'पिछला', 'अगला', 'और कॉपी करें',
    'कॉपी करके अगले पर जाएँ, केवल चयनित पंक्तियाँ कॉपी करें या सब कुछ कॉपी करें',
    'पहले या आखिरी अंतर पर जाएँ',
    'संशोधित', 'डिस्क पर अभी तक न सहेजे गए बदलाव: %s',
    'पहले किसी अंतर पर क्लिक करें या अगला का उपयोग करें',
    'FastMerge: बटनों पर अब टेक्स्ट है, और नीचे की पंक्ति माउस के नीचे वाले बटन को समझाती है।',
    'फ़ाइल के ऊपर [{M}]: उस ओर अभी तक न सहेजे गए बदलाव हैं।');
  PutBar(alRussian,
    'Предыдущее', 'Следующее', 'Копировать ещё',
    'Копировать и перейти к следующему, копировать только выбранные строки или копировать всё',
    'Перейти к первому или последнему различию',
    'Изменён', 'Изменения, ещё не сохранённые на диск: %s',
    'Сначала щёлкните различие или нажмите «Следующее»',
    'FastMerge: у кнопок теперь есть текст, а нижняя строка поясняет кнопку под указателем мыши.',
    '[{M}] над файлом: на этой стороне есть несохранённые изменения.');
  PutBar(alKorean,
    '이전', '다음', '추가 복사',
    '복사 후 다음으로 이동, 선택한 줄만 복사 또는 모두 복사',
    '첫 번째 또는 마지막 차이로 이동',
    '수정됨', '아직 디스크에 저장되지 않은 변경: %s',
    '먼저 차이를 클릭하거나 다음을 사용하세요',
    'FastMerge: 이제 버튼에 글자가 있고, 아래 줄에 마우스가 가리키는 버튼의 설명이 표시됩니다.',
    '파일 위의 [{M}]: 해당 쪽에 아직 저장되지 않은 변경이 있습니다.');
  PutBar(alDutch,
    'Vorige', 'Volgende', 'Meer kopiëren',
    'Kopiëren en naar het volgende gaan, alleen de geselecteerde regels of alles kopiëren',
    'Naar het eerste of laatste verschil gaan',
    'Gewijzigd', 'Wijzigingen die nog niet op schijf zijn opgeslagen: %s',
    'Klik eerst op een verschil of gebruik Volgende',
    'FastMerge: de knoppen hebben nu tekst, en de onderste regel legt de knop onder de muis uit.',
    '[{M}] boven een bestand: die kant heeft nog niet opgeslagen wijzigingen.');
  PutBar(alTurkish,
    'Önceki', 'Sonraki', 'Daha fazla kopyala',
    'Kopyala ve sonrakine git, yalnızca seçili satırları kopyala veya tümünü kopyala',
    'İlk veya son farka git',
    'Değiştirildi', 'Henüz diske kaydedilmemiş değişiklikler: %s',
    'Önce bir farka tıklayın veya Sonraki düğmesini kullanın',
    'FastMerge: düğmelerde artık metin var ve alttaki satır farenin altındaki düğmeyi açıklıyor.',
    'Dosyanın üstünde [{M}]: o tarafta henüz kaydedilmemiş değişiklikler var.');
  PutBar(alUkrainian,
    'Попередня', 'Наступна', 'Копіювати ще',
    'Копіювати й перейти до наступної, копіювати лише вибрані рядки або копіювати все',
    'Перейти до першої або останньої відмінності',
    'Змінено', 'Зміни, ще не збережені на диск: %s',
    'Спершу клацніть відмінність або натисніть «Наступна»',
    'FastMerge: кнопки тепер мають текст, а нижній рядок пояснює кнопку під вказівником миші.',
    '[{M}] над файлом: на цьому боці є ще не збережені зміни.');
  PutBar(alThai,
    'ก่อนหน้า', 'ถัดไป', 'คัดลอกเพิ่มเติม',
    'คัดลอกแล้วไปยังรายการถัดไป คัดลอกเฉพาะบรรทัดที่เลือก หรือคัดลอกทั้งหมด',
    'ไปยังความแตกต่างแรกหรือสุดท้าย',
    'แก้ไขแล้ว', 'การเปลี่ยนแปลงที่ยังไม่ได้บันทึกลงดิสก์: %s',
    'คลิกความแตกต่างก่อน หรือใช้ปุ่มถัดไป',
    'FastMerge: ปุ่มต่าง ๆ มีข้อความแล้ว และบรรทัดล่างจะอธิบายปุ่มที่อยู่ใต้เมาส์',
    '[{M}] เหนือไฟล์: ด้านนั้นมีการเปลี่ยนแปลงที่ยังไม่ได้บันทึก');
  PutBar(alGreek,
    'Προηγούμενη', 'Επόμενη', 'Περισσότερη αντιγραφή',
    'Αντιγραφή και μετάβαση στην επόμενη, αντιγραφή μόνο των επιλεγμένων γραμμών ή αντιγραφή όλων',
    'Μετάβαση στην πρώτη ή στην τελευταία διαφορά',
    'Τροποποιημένο', 'Αλλαγές που δεν έχουν αποθηκευτεί ακόμη στον δίσκο: %s',
    'Κάντε πρώτα κλικ σε μια διαφορά ή χρησιμοποιήστε το Επόμενη',
    'FastMerge: τα κουμπιά έχουν πλέον κείμενο και η κάτω γραμμή εξηγεί το κουμπί κάτω από το ποντίκι.',
    '[{M}] πάνω από ένα αρχείο: εκείνη η πλευρά έχει αλλαγές που δεν έχουν αποθηκευτεί.');
  PutBar(alNorwegian,
    'Forrige', 'Neste', 'Kopier mer',
    'Kopier og gå til neste, kopier bare de merkede linjene eller kopier alt',
    'Gå til den første eller siste forskjellen',
    'Endret', 'Endringer som ennå ikke er lagret på disken: %s',
    'Klikk på en forskjell først, eller bruk Neste',
    'FastMerge: knappene har nå tekst, og den nederste linjen forklarer knappen under musen.',
    '[{M}] over en fil: den siden har endringer som ennå ikke er lagret.');
  PutBar(alSwedish,
    'Föregående', 'Nästa', 'Kopiera mer',
    'Kopiera och gå till nästa, kopiera bara de markerade raderna eller kopiera allt',
    'Gå till den första eller sista skillnaden',
    'Ändrad', 'Ändringar som ännu inte sparats på disken: %s',
    'Klicka först på en skillnad eller använd Nästa',
    'FastMerge: knapparna har nu text, och den nedersta raden förklarar knappen under musen.',
    '[{M}] ovanför en fil: den sidan har ändringar som ännu inte sparats.');
  PutBar(alDanish,
    'Forrige', 'Næste', 'Kopiér mere',
    'Kopiér og gå til næste, kopiér kun de markerede linjer eller kopiér alt',
    'Gå til den første eller sidste forskel',
    'Ændret', 'Ændringer, der endnu ikke er gemt på disken: %s',
    'Klik først på en forskel, eller brug Næste',
    'FastMerge: knapperne har nu tekst, og den nederste linje forklarer knappen under musen.',
    '[{M}] over en fil: den side har ændringer, der endnu ikke er gemt.');
  PutBar(alIcelandic,
    'Fyrri', 'Næsti', 'Afrita meira',
    'Afrita og fara í næsta, afrita aðeins valdar línur eða afrita allt',
    'Fara í fyrsta eða síðasta mismun',
    'Breytt', 'Breytingar sem ekki hafa verið vistaðar á disk: %s',
    'Smelltu fyrst á mismun eða notaðu Næsti',
    'FastMerge: hnapparnir hafa nú texta og neðsta línan útskýrir hnappinn undir músinni.',
    '[{M}] fyrir ofan skrá: sú hlið er með óvistaðar breytingar.');
  PutBar(alFinnish,
    'Edellinen', 'Seuraava', 'Kopioi lisää',
    'Kopioi ja siirry seuraavaan, kopioi vain valitut rivit tai kopioi kaikki',
    'Siirry ensimmäiseen tai viimeiseen eroon',
    'Muokattu', 'Muutoksia, joita ei ole vielä tallennettu levylle: %s',
    'Napsauta ensin eroa tai käytä Seuraava-painiketta',
    'FastMerge: painikkeissa on nyt teksti, ja alin rivi selittää hiiren alla olevan painikkeen.',
    '[{M}] tiedoston yläpuolella: sillä puolella on tallentamattomia muutoksia.');
  PutBar(alVietnamese,
    'Trước', 'Tiếp', 'Sao chép thêm',
    'Sao chép và đến khác biệt tiếp theo, chỉ sao chép các dòng đã chọn hoặc sao chép tất cả',
    'Đến khác biệt đầu tiên hoặc cuối cùng',
    'Đã sửa đổi', 'Thay đổi chưa lưu vào đĩa: %s',
    'Hãy nhấp vào một khác biệt trước hoặc dùng nút Tiếp',
    'FastMerge: các nút nay đã có chữ, và dòng dưới cùng giải thích nút đang nằm dưới con trỏ chuột.',
    '[{M}] phía trên một tệp: bên đó có thay đổi chưa được lưu.');
end;

end.
