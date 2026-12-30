unit uI18nSmallScreen;

{ Bloco da ajuda (F1) da versao com o modo compacto para janelas pequenas, nos 30 idiomas. }

interface

uses
  uI18nFileFormat;

procedure AddSmallScreenTexts(const APut: TFFmtPut);

implementation

uses
  uI18n;

const
  cHelpKey = 'FF_HELP.RecentFeaturesBlock15';
  cHelpVersions = ' (v3.0.5.302)';

procedure AddSmallScreenTexts(const APut: TFFmtPut);

  procedure Put(ALang: TAppLanguage; const ATitle, A1, A2, A3: string);
  begin
    APut(ALang, cHelpKey, ATitle + cHelpVersions + #13#10 + StringOfChar('-', 63) +
      #13#10'  ' + A1 + #13#10'  ' + A2 + #13#10'  ' + A3 + #13#10);
  end;

begin
  Put(alEnglish, 'RECENT UPDATES',
    'Small windows (from 800x600): the bars take less room, and every tab, panel and dialog fit' +
      's or scrolls.',
    'CSV mode shows each value in its own column also in files opened instantly.',
    'AI Assistant: when the window is low the panel scrolls, so the question and the answer sta' +
      'y within reach.');
  Put(alPortuguese, 'ATUALIZAÇÕES RECENTES',
    'Janelas pequenas (a partir de 800x600): as barras ocupam menos espaço, e cada aba, painel ' +
      'e diálogo cabe na tela ou rola.',
    'O modo CSV mostra cada valor na sua coluna também nos arquivos abertos instantaneamente.',
    'Assistente IA: em janelas baixas o painel rola, e a pergunta e a resposta ficam sempre ace' +
      'ssíveis.');
  Put(alPortuguesePT, 'ATUALIZAÇÕES RECENTES',
    'Janelas pequenas (a partir de 800x600): as barras ocupam menos espaço, e cada separador, p' +
      'ainel e diálogo cabe no ecrã ou desliza.',
    'O modo CSV mostra cada valor na sua coluna também nos ficheiros abertos instantaneamente.',
    'Assistente IA: em janelas baixas o painel desliza, e a pergunta e a resposta ficam sempre ' +
      'acessíveis.');
  Put(alSpanish, 'ACTUALIZACIONES RECIENTES',
    'Ventanas pequeñas (desde 800x600): las barras ocupan menos espacio, y cada pestaña, panel ' +
      'y diálogo cabe o se desplaza.',
    'El modo CSV muestra cada valor en su columna también en los archivos abiertos al instante.',
    'Asistente de IA: en ventanas bajas el panel se desplaza, y la pregunta y la respuesta qued' +
      'an siempre accesibles.');
  Put(alFrench, 'MISES À JOUR RÉCENTES',
    'Petites fenêtres (à partir de 800x600) : les barres prennent moins de place, et chaque ong' +
      'let, panneau et boîte de dialogue tient ou défile.',
    'Le mode CSV affiche chaque valeur dans sa colonne, même dans les fichiers ouverts instanta' +
      'nément.',
    'Assistant IA : dans une fenêtre basse, le panneau défile ; la question et la réponse reste' +
      'nt accessibles.');
  Put(alGerman, 'AKTUELLE UPDATES',
    'Kleine Fenster (ab 800x600): Die Leisten brauchen weniger Platz, und jeder Tab, Bereich un' +
      'd Dialog passt oder lässt sich scrollen.',
    'Der CSV-Modus zeigt jeden Wert in seiner Spalte, auch bei sofort geöffneten Dateien.',
    'KI-Assistent: In niedrigen Fenstern lässt sich der Bereich scrollen, Frage und Antwort ble' +
      'iben erreichbar.');
  Put(alItalian, 'AGGIORNAMENTI RECENTI',
    'Finestre piccole (da 800x600): le barre occupano meno spazio e ogni scheda, pannello e fin' +
      'estra di dialogo entra o scorre.',
    'La modalità CSV mostra ogni valore nella sua colonna anche nei file aperti all''istante.',
    'Assistente IA: nelle finestre basse il pannello scorre, e domanda e risposta restano raggi' +
      'ungibili.');
  Put(alPolish, 'OSTATNIE AKTUALIZACJE',
    'Małe okna (od 800x600): paski zajmują mniej miejsca, a każda karta, panel i okno dialogowe' +
      ' mieści się lub przewija.',
    'Tryb CSV pokazuje każdą wartość w jej kolumnie także w plikach otwartych natychmiast.',
    'Asystent AI: w niskim oknie panel się przewija, więc pytanie i odpowiedź są zawsze dostępn' +
      'e.');
  Put(alRomanian, 'ACTUALIZĂRI RECENTE',
    'Ferestre mici (de la 800x600): barele ocupă mai puțin loc, iar fiecare filă, panou și dial' +
      'og încape sau derulează.',
    'Modul CSV arată fiecare valoare în coloana ei și în fișierele deschise instantaneu.',
    'Asistentul AI: în ferestrele joase panoul derulează, iar întrebarea și răspunsul rămân acc' +
      'esibile.');
  Put(alHungarian, 'FRISSÍTÉSEK',
    'Kis ablakok (800x600-tól): a sávok kevesebb helyet foglalnak, és minden lap, panel és párb' +
      'eszédablak elfér vagy görgethető.',
    'A CSV mód minden értéket a saját oszlopában mutat az azonnal megnyitott fájlokban is.',
    'AI-asszisztens: alacsony ablakban a panel görgethető, így a kérdés és a válasz mindig elér' +
      'hető.');
  Put(alCzech, 'NOVÉ AKTUALIZACE',
    'Malá okna (od 800x600): lišty zabírají méně místa a každá karta, panel i dialog se vejde n' +
      'ebo posouvá.',
    'Režim CSV zobrazuje každou hodnotu ve vlastním sloupci i u okamžitě otevřených souborů.',
    'Asistent AI: v nízkém okně se panel posouvá, takže otázka i odpověď zůstávají dostupné.');
  Put(alJapanese, '最近の更新',
    '小さいウィンドウ (800x600 以上): バーの高さを抑え、すべてのタブ、パネル、ダイアログが収まるかスクロールできます。',
    'CSV モードは、即時に開いたファイルでも各値をそれぞれの列に表示します。',
    'AI アシスタント: 低いウィンドウではパネルがスクロールし、質問と回答に常にアクセスできます。');
  Put(alChineseSimplified, '近期更新',
    '小窗口（800x600 起）：各栏占用更少空间，每个选项卡、面板和对话框都能完整显示或滚动。',
    'CSV 模式在即时打开的文件中也会将每个值显示在各自的列中。',
    'AI 助手：窗口较矮时面板可滚动，问题和回答始终可见可用。');
  Put(alChineseTraditional, '近期更新',
    '小視窗（800x600 起）：各列占用更少空間，每個分頁、面板和對話方塊都能完整顯示或捲動。',
    'CSV 模式在即時開啟的檔案中也會將每個值顯示在各自的欄中。',
    'AI 助理：視窗較矮時面板可捲動，問題和回答始終可以使用。');
  Put(alArabic, 'التحديثات الأخيرة',
    'النوافذ الصغيرة (بدءًا من 800x600): تشغل الأشرطة مساحة أقل، وكل تبويب ولوحة ومربع حوار يظه' +
      'ر كاملًا أو يقبل التمرير.',
    'يعرض وضع CSV كل قيمة في عمودها حتى في الملفات المفتوحة فورًا.',
    'مساعد الذكاء الاصطناعي: في النوافذ المنخفضة تقبل اللوحة التمرير، فيبقى السؤال والجواب في ا' +
      'لمتناول.');
  Put(alHebrew, 'עדכונים אחרונים',
    'חלונות קטנים (מ-800x600): הסרגלים תופסים פחות מקום, וכל כרטיסייה, חלונית ותיבת דו-שיח נכנס' +
      'ת במלואה או נגללת.',
    'מצב CSV מציג כל ערך בעמודה שלו גם בקבצים שנפתחו מיידית.',
    'עוזר ה-AI: בחלון נמוך החלונית נגללת, והשאלה והתשובה נשארות נגישות.');
  Put(alHindi, 'हाल के अपडेट',
    'छोटी विंडो (800x600 से): बार कम जगह लेते हैं, और हर टैब, पैनल और संवाद पूरा दिखता है या स्' +
      'क्रॉल होता है।',
    'CSV मोड तुरंत खोली गई फ़ाइलों में भी हर मान को उसके अपने कॉलम में दिखाता है।',
    'AI सहायक: कम ऊँचाई वाली विंडो में पैनल स्क्रॉल होता है, इसलिए प्रश्न और उत्तर हमेशा पहुँच ' +
      'में रहते हैं।');
  Put(alRussian, 'НЕДАВНИЕ ОБНОВЛЕНИЯ',
    'Небольшие окна (от 800x600): панели занимают меньше места, а каждая вкладка, панель и диал' +
      'ог помещается или прокручивается.',
    'Режим CSV показывает каждое значение в своём столбце и в мгновенно открытых файлах.',
    'ИИ-помощник: в низком окне панель прокручивается, вопрос и ответ всегда доступны.');
  Put(alKorean, '최근 업데이트',
    '작은 창(800x600부터): 막대가 공간을 덜 차지하고 모든 탭, 패널, 대화 상자가 맞춰지거나 스크롤됩니다.',
    'CSV 모드는 즉시 열린 파일에서도 각 값을 해당 열에 표시합니다.',
    'AI 도우미: 창이 낮으면 패널이 스크롤되어 질문과 답변을 항상 사용할 수 있습니다.');
  Put(alDutch, 'RECENTE UPDATES',
    'Kleine vensters (vanaf 800x600): de balken nemen minder ruimte in en elk tabblad, paneel e' +
      'n dialoogvenster past of schuift.',
    'De CSV-modus toont elke waarde in de eigen kolom, ook in direct geopende bestanden.',
    'AI-assistent: in een laag venster schuift het paneel, zodat vraag en antwoord bereikbaar b' +
      'lijven.');
  Put(alTurkish, 'SON GÜNCELLEMELER',
    'Küçük pencereler (800x600 ve üzeri): çubuklar daha az yer kaplar; her sekme, panel ve ilet' +
      'işim kutusu sığar veya kaydırılır.',
    'CSV modu, anında açılan dosyalarda da her değeri kendi sütununda gösterir.',
    'Yapay zekâ yardımcısı: alçak pencerede panel kaydırılır; soru ve yanıt her zaman erişilebi' +
      'lir kalır.');
  Put(alUkrainian, 'ОСТАННІ ОНОВЛЕННЯ',
    'Невеликі вікна (від 800x600): панелі займають менше місця, а кожна вкладка, панель і діало' +
      'г вміщується або прокручується.',
    'Режим CSV показує кожне значення у своєму стовпці й у миттєво відкритих файлах.',
    'ШІ-помічник: у низькому вікні панель прокручується, запитання й відповідь завжди доступні.');
  Put(alThai, 'อัปเดตล่าสุด',
    'หน้าต่างขนาดเล็ก (ตั้งแต่ 800x600): แถบต่าง ๆ ใช้พื้นที่น้อยลง และทุกแท็บ แผง และกล่องโต้ต' +
      'อบแสดงครบหรือเลื่อนได้',
    'โหมด CSV แสดงแต่ละค่าในคอลัมน์ของตนเอง รวมถึงไฟล์ที่เปิดแบบทันที',
    'ผู้ช่วย AI: เมื่อหน้าต่างเตี้ย แผงจะเลื่อนได้ จึงเข้าถึงคำถามและคำตอบได้เสมอ');
  Put(alGreek, 'ΠΡΟΣΦΑΤΕΣ ΕΝΗΜΕΡΩΣΕΙΣ',
    'Μικρά παράθυρα (από 800x600): οι γραμμές πιάνουν λιγότερο χώρο και κάθε καρτέλα, πίνακας κ' +
      'αι παράθυρο διαλόγου χωράει ή κυλά.',
    'Η λειτουργία CSV δείχνει κάθε τιμή στη στήλη της και στα αρχεία που ανοίγουν άμεσα.',
    'Βοηθός AI: σε χαμηλό παράθυρο ο πίνακας κυλά, ώστε η ερώτηση και η απάντηση να είναι πάντα' +
      ' προσβάσιμες.');
  Put(alNorwegian, 'NYLIGE OPPDATERINGER',
    'Små vinduer (fra 800x600): linjene tar mindre plass, og hver fane, hvert panel og hver dia' +
      'logboks får plass eller kan rulles.',
    'CSV-modus viser hver verdi i sin egen kolonne også i filer som åpnes umiddelbart.',
    'AI-assistent: i et lavt vindu kan panelet rulles, så spørsmålet og svaret alltid er tilgje' +
      'ngelige.');
  Put(alSwedish, 'SENASTE UPPDATERINGAR',
    'Små fönster (från 800x600): fälten tar mindre plats, och varje flik, panel och dialogruta ' +
      'får plats eller kan rullas.',
    'CSV-läget visar varje värde i sin egen kolumn även i filer som öppnas direkt.',
    'AI-assistenten: i ett lågt fönster kan panelen rullas, så att frågan och svaret alltid går' +
      ' att nå.');
  Put(alDanish, 'SENESTE OPDATERINGER',
    'Små vinduer (fra 800x600): linjerne fylder mindre, og hver fane, hvert panel og hver dialo' +
      'gboks kan være der eller rulles.',
    'CSV-tilstand viser hver værdi i sin egen kolonne, også i filer der åbnes øjeblikkeligt.',
    'AI-assistent: i et lavt vindue kan panelet rulles, så spørgsmålet og svaret altid kan nås.');
  Put(alIcelandic, 'NÝLEGAR UPPFÆRSLUR',
    'Litlir gluggar (frá 800x600): stikurnar taka minna pláss og hver flipi, spjald og gluggi k' +
      'emst fyrir eða skrunast.',
    'CSV-hamur sýnir hvert gildi í sínum dálki, einnig í skrám sem opnast samstundis.',
    'Gervigreindaraðstoð: í lágum glugga skrunast spjaldið, svo spurningin og svarið eru alltaf' +
      ' aðgengileg.');
  Put(alFinnish, 'VIIMEISIMMÄT PÄIVITYKSET',
    'Pienet ikkunat (alkaen 800x600): palkit vievät vähemmän tilaa, ja jokainen välilehti, pane' +
      'eli ja valintaikkuna mahtuu tai vierii.',
    'CSV-tila näyttää jokaisen arvon omassa sarakkeessaan myös heti avatuissa tiedostoissa.',
    'Tekoälyavustaja: matalassa ikkunassa paneeli vierii, joten kysymys ja vastaus ovat aina sa' +
      'atavilla.');
  Put(alVietnamese, 'CẬP NHẬT GẦN ĐÂY',
    'Cửa sổ nhỏ (từ 800x600): các thanh chiếm ít chỗ hơn, mọi thẻ, bảng và hộp thoại đều vừa ho' +
      'ặc cuộn được.',
    'Chế độ CSV hiển thị từng giá trị trong cột riêng, kể cả với tệp được mở tức thì.',
    'Trợ lý AI: khi cửa sổ thấp, bảng sẽ cuộn được nên câu hỏi và câu trả lời luôn trong tầm ta' +
      'y.');
end;

end.
