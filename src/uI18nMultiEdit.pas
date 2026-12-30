unit uI18nMultiEdit;

{ Editar varias linhas de uma vez: menu, preferencias, avisos e bloco da ajuda (F1), nos 30 idiomas. }

interface

uses
  uI18nFileFormat;

procedure AddMultiEditTexts(const APut: TFFmtPut);

implementation

uses
  uI18n;

const
  cHelpKey = 'FF_HELP.RecentFeaturesBlock16';
  cHelpVersions = ' (v3.0.5.303)';
  cKeys: array[0..7] of string = (
    'MultiEdit.Menu',
    'MultiEdit.PrefMaxLines',
    'MultiEdit.PrefOtherActions',
    'MultiEdit.OtherLimitsHint',
    'MultiEdit.LineBlocked',
    'MultiEdit.TooBig',
    'MultiEdit.UndoAsk',
    'MultiEdit.RedoAsk');

procedure AddMultiEditTexts(const APut: TFFmtPut);

  { ATexts: na ordem de cKeys; depois o titulo e as tres linhas da ajuda. }
  procedure Put(ALang: TAppLanguage; const ATexts: array of string);
  var
    I: Integer;
  begin
    for I := 0 to High(cKeys) do
      APut(ALang, cKeys[I], ATexts[I]);
    APut(ALang, cHelpKey, ATexts[8] + cHelpVersions + #13#10 + StringOfChar('-', 63) +
      #13#10'  ' + ATexts[9] + #13#10'  ' + ATexts[10] + #13#10'  ' + ATexts[11] + #13#10);
  end;

begin
  Put(alEnglish, [
    'Edit selected lines (up to %d)...',
    'Maximum lines to edit at once',
    'Maximum lines to copy, clear, export or ask AI',
    'Copy, clear, export and Ask AI share this limit. Edit, anonymize, merge and translate have' +
      ' their own limits in Options.',
    'Line %d cannot be edited here: it is longer than %d KB or has control characters (such as ' +
      'NUL). Nothing was changed.',
    'The selected lines add up to more than %d MB. Select fewer lines.',
    'Undo the change to %d line(s), starting at line %d? The previous content will be restored.',
    'Redo the change to %d line(s), starting at line %d?',
    'RECENT UPDATES',
    'Edit several lines at once: select them and use the right-click menu or Ctrl+Shift+Y. Each' +
      ' row shows its line number, and a before/after preview comes before saving.',
    'The limit (100 lines by default) is in Options > Preferences.',
    'All lines are saved in one pass, with a single undo, also in huge files opened instantly.']);
  Put(alPortuguese, [
    'Editar linhas selecionadas (até %d)...',
    'Máximo de linhas para editar de uma vez',
    'Máximo de linhas para copiar, limpar, exportar ou perguntar à IA',
    'Copiar, limpar, exportar e Perguntar à IA usam este limite. Editar, descaracterizar, mescl' +
      'ar e traduzir têm limites próprios em Opções.',
    'A linha %d não pode ser editada aqui: ela passa de %d KB ou tem caracteres de controle (co' +
      'mo NUL). Nada foi alterado.',
    'As linhas selecionadas somam mais de %d MB. Selecione menos linhas.',
    'Desfazer a alteração de %d linha(s), a partir da linha %d? O conteúdo anterior será restau' +
      'rado.',
    'Refazer a alteração de %d linha(s), a partir da linha %d?',
    'ATUALIZAÇÕES RECENTES',
    'Editar várias linhas de uma vez: selecione e use o botão direito do mouse ou Ctrl+Shift+Y.' +
      ' Cada linha mostra o seu número, e uma prévia de antes e depois aparece antes de salvar.',
    'O limite (100 linhas por padrão) fica em Opções > Preferências.',
    'Todas as linhas são gravadas em uma só passada, com um único desfazer, também em arquivos ' +
      'enormes abertos instantaneamente.']);
  Put(alPortuguesePT, [
    'Editar linhas selecionadas (até %d)...',
    'Máximo de linhas para editar de uma vez',
    'Máximo de linhas para copiar, limpar, exportar ou perguntar à IA',
    'Copiar, limpar, exportar e Perguntar à IA usam este limite. Editar, anonimizar, mesclar e ' +
      'traduzir têm limites próprios em Opções.',
    'A linha %d não pode ser editada aqui: ultrapassa %d KB ou tem caracteres de controlo (como' +
      ' NUL). Nada foi alterado.',
    'As linhas selecionadas somam mais de %d MB. Selecione menos linhas.',
    'Anular a alteração de %d linha(s), a partir da linha %d? O conteúdo anterior será reposto.',
    'Refazer a alteração de %d linha(s), a partir da linha %d?',
    'ATUALIZAÇÕES RECENTES',
    'Editar várias linhas de uma vez: selecione-as e use o botão direito do rato ou Ctrl+Shift+' +
      'Y. Cada linha mostra o seu número, e uma pré-visualização de antes e depois aparece antes ' +
      'de guardar.',
    'O limite (100 linhas por predefinição) está em Opções > Preferências.',
    'Todas as linhas são gravadas numa só passagem, com um único anular, também em ficheiros en' +
      'ormes abertos instantaneamente.']);
  Put(alSpanish, [
    'Editar líneas seleccionadas (hasta %d)...',
    'Máximo de líneas para editar a la vez',
    'Máximo de líneas para copiar, borrar, exportar o preguntar a la IA',
    'Copiar, borrar, exportar y Preguntar a la IA usan este límite. Editar, anonimizar, combina' +
      'r y traducir tienen límites propios en Opciones.',
    'La línea %d no se puede editar aquí: supera los %d KB o tiene caracteres de control (como ' +
      'NUL). No se cambió nada.',
    'Las líneas seleccionadas suman más de %d MB. Seleccione menos líneas.',
    '¿Deshacer el cambio de %d línea(s), a partir de la línea %d? Se restaurará el contenido an' +
      'terior.',
    '¿Rehacer el cambio de %d línea(s), a partir de la línea %d?',
    'ACTUALIZACIONES RECIENTES',
    'Editar varias líneas a la vez: selecciónelas y use el botón derecho del ratón o Ctrl+Shift' +
      '+Y. Cada fila muestra su número de línea, y antes de guardar aparece una vista previa del ' +
      'antes y el después.',
    'El límite (100 líneas de forma predeterminada) está en Opciones > Preferencias.',
    'Todas las líneas se guardan en una sola pasada, con un único deshacer, también en archivos' +
      ' enormes abiertos al instante.']);
  Put(alFrench, [
    'Modifier les lignes sélectionnées (jusqu''à %d)...',
    'Nombre maximal de lignes à modifier à la fois',
    'Nombre maximal de lignes à copier, effacer, exporter ou demander à l''IA',
    'Copier, effacer, exporter et Demander à l''IA partagent cette limite. Modifier, anonymiser,' +
      ' fusionner et traduire ont leurs limites dans Options.',
    'La ligne %d ne peut pas être modifiée ici : elle dépasse %d Ko ou contient des caractères ' +
      'de contrôle (comme NUL). Rien n''a été modifié.',
    'Les lignes sélectionnées dépassent %d Mo au total. Sélectionnez moins de lignes.',
    'Annuler la modification de %d ligne(s), à partir de la ligne %d ? Le contenu précédent ser' +
      'a rétabli.',
    'Rétablir la modification de %d ligne(s), à partir de la ligne %d ?',
    'MISES À JOUR RÉCENTES',
    'Modifier plusieurs lignes à la fois : sélectionnez-les puis utilisez le clic droit ou Ctrl' +
      '+Shift+Y. Chaque ligne affiche son numéro, et un aperçu avant/après s''affiche avant l''enre' +
      'gistrement.',
    'La limite (100 lignes par défaut) se trouve dans Options > Préférences.',
    'Toutes les lignes sont enregistrées en une seule passe, avec une seule annulation, même da' +
      'ns les fichiers énormes ouverts instantanément.']);
  Put(alGerman, [
    'Ausgewählte Zeilen bearbeiten (bis zu %d)...',
    'Maximale Zeilen zum gleichzeitigen Bearbeiten',
    'Maximale Zeilen zum Kopieren, Leeren, Exportieren oder Fragen an die KI',
    'Kopieren, Leeren, Exportieren und KI fragen teilen sich dieses Limit. Bearbeiten, Anonymis' +
      'ieren, Zusammenführen und Übersetzen haben eigene Limits in den Optionen.',
    'Zeile %d kann hier nicht bearbeitet werden: Sie ist länger als %d KB oder enthält Steuerze' +
      'ichen (z. B. NUL). Es wurde nichts geändert.',
    'Die ausgewählten Zeilen sind zusammen größer als %d MB. Wählen Sie weniger Zeilen aus.',
    'Änderung an %d Zeile(n) ab Zeile %d rückgängig machen? Der vorherige Inhalt wird wiederher' +
      'gestellt.',
    'Änderung an %d Zeile(n) ab Zeile %d wiederholen?',
    'AKTUELLE UPDATES',
    'Mehrere Zeilen gleichzeitig bearbeiten: auswählen und Rechtsklick oder Strg+Umschalt+Y ver' +
      'wenden. Jede Zeile zeigt ihre Nummer, und vor dem Speichern erscheint eine Vorher/Nachher-' +
      'Vorschau.',
    'Das Limit (standardmäßig 100 Zeilen) steht unter Optionen > Einstellungen.',
    'Alle Zeilen werden in einem Durchgang gespeichert und mit einem Schritt rückgängig gemacht' +
      ', auch in riesigen, sofort geöffneten Dateien.']);
  Put(alItalian, [
    'Modifica righe selezionate (fino a %d)...',
    'Numero massimo di righe da modificare insieme',
    'Righe massime da copiare, cancellare, esportare o chiedere all''IA',
    'Copia, cancella, esporta e Chiedi all''IA usano questo limite. Modifica, anonimizza, unisci' +
      ' e traduci hanno limiti propri in Opzioni.',
    'La riga %d non può essere modificata qui: supera %d KB o contiene caratteri di controllo (' +
      'come NUL). Non è stato modificato nulla.',
    'Le righe selezionate superano in totale %d MB. Seleziona meno righe.',
    'Annullare la modifica di %d riga/righe, a partire dalla riga %d? Verrà ripristinato il con' +
      'tenuto precedente.',
    'Ripetere la modifica di %d riga/righe, a partire dalla riga %d?',
    'AGGIORNAMENTI RECENTI',
    'Modifica di più righe insieme: selezionale e usa il tasto destro del mouse o Ctrl+Shift+Y.' +
      ' Ogni riga mostra il suo numero, e prima del salvataggio appare un''anteprima prima/dopo.',
    'Il limite (100 righe per impostazione predefinita) è in Opzioni > Preferenze.',
    'Tutte le righe vengono salvate in un solo passaggio, con un unico annullamento, anche nei ' +
      'file enormi aperti all''istante.']);
  Put(alPolish, [
    'Edytuj zaznaczone wiersze (do %d)...',
    'Maksymalna liczba wierszy edytowanych naraz',
    'Kopiowanie, czyszczenie, eksport, pytanie AI: maks. wierszy',
    'Kopiowanie, czyszczenie, eksport i Zapytaj AI używają tego limitu. Edycja, anonimizacja, s' +
      'calanie i tłumaczenie mają własne limity w Opcjach.',
    'Wiersza %d nie można tu edytować: ma więcej niż %d KB lub zawiera znaki sterujące (np. NUL' +
      '). Niczego nie zmieniono.',
    'Zaznaczone wiersze mają łącznie ponad %d MB. Zaznacz mniej wierszy.',
    'Cofnąć zmianę wierszy (liczba: %d), począwszy od wiersza %d? Poprzednia treść zostanie prz' +
      'ywrócona.',
    'Ponowić zmianę wierszy (liczba: %d), począwszy od wiersza %d?',
    'OSTATNIE AKTUALIZACJE',
    'Edycja wielu wierszy naraz: zaznacz je i użyj prawego przycisku myszy lub Ctrl+Shift+Y. Ka' +
      'żdy wiersz pokazuje swój numer, a przed zapisem pojawia się podgląd przed i po zmianie.',
    'Limit (domyślnie 100 wierszy) znajduje się w Opcje > Preferencje.',
    'Wszystkie wiersze są zapisywane w jednym przebiegu i cofane jednym krokiem, także w ogromn' +
      'ych plikach otwartych natychmiast.']);
  Put(alRomanian, [
    'Editează liniile selectate (până la %d)...',
    'Număr maxim de linii de editat odată',
    'Număr maxim de linii de copiat, șters, exportat sau întrebat IA',
    'Copierea, ștergerea, exportul și Întreabă IA folosesc această limită. Editarea, anonimizar' +
      'ea, îmbinarea și traducerea au limite proprii în Opțiuni.',
    'Linia %d nu poate fi editată aici: depășește %d KB sau conține caractere de control (precu' +
      'm NUL). Nu s-a modificat nimic.',
    'Liniile selectate depășesc în total %d MB. Selectați mai puține linii.',
    'Anulați modificarea a %d linii, începând cu linia %d? Conținutul anterior va fi restaurat.',
    'Refaceți modificarea a %d linii, începând cu linia %d?',
    'ACTUALIZĂRI RECENTE',
    'Editarea mai multor linii odată: selectați-le și folosiți clic dreapta sau Ctrl+Shift+Y. F' +
      'iecare rând își arată numărul, iar înainte de salvare apare o previzualizare înainte/după.',
    'Limita (implicit 100 de linii) se află în Opțiuni > Preferințe.',
    'Toate liniile se salvează într-o singură trecere, cu o singură anulare, și în fișierele ur' +
      'iașe deschise instantaneu.']);
  Put(alHungarian, [
    'Kijelölt sorok szerkesztése (legfeljebb %d)...',
    'Egyszerre szerkeszthető sorok maximális száma',
    'Másolás, törlés, export vagy AI-kérés maximális sorszáma',
    'A másolás, a törlés, az export és az AI-kérés ezt a korlátot használja. A szerkesztés, az ' +
      'anonimizálás, az összefűzés és a fordítás saját korlátot kap a Beállításokban.',
    'A(z) %d. sor itt nem szerkeszthető: hosszabb, mint %d KB, vagy vezérlőkaraktert (például N' +
      'UL) tartalmaz. Semmi sem változott.',
    'A kijelölt sorok együttes mérete meghaladja a(z) %d MB-ot. Jelöljön ki kevesebb sort.',
    'Visszavonja %d sor módosítását a(z) %d. sortól kezdve? Az előző tartalom visszaáll.',
    'Újra végrehajtja %d sor módosítását a(z) %d. sortól kezdve?',
    'FRISSÍTÉSEK',
    'Több sor szerkesztése egyszerre: jelölje ki őket, majd használja a jobb egérgombot vagy a ' +
      'Ctrl+Shift+Y billentyűket. Minden sor mutatja a sorszámát, mentés előtt pedig előtte/utána' +
      ' előnézet jelenik meg.',
    'A korlát (alapértelmezés szerint 100 sor) a Beállítások > Preferenciák alatt módosítható.',
    'Minden sor egyetlen menetben mentődik, egyetlen visszavonással, az azonnal megnyitott óriá' +
      'si fájlokban is.']);
  Put(alCzech, [
    'Upravit vybrané řádky (až %d)...',
    'Maximální počet řádků upravovaných najednou',
    'Kopírování, vymazání, export, dotaz na AI: max. řádků',
    'Kopírování, vymazání, export a Dotaz na AI sdílejí tento limit. Úpravy, anonymizace, slouč' +
      'ení a překlad mají vlastní limity v Možnostech.',
    'Řádek %d zde nelze upravit: je delší než %d KB nebo obsahuje řídicí znaky (například NUL).' +
      ' Nic se nezměnilo.',
    'Vybrané řádky mají dohromady více než %d MB. Vyberte méně řádků.',
    'Vrátit změnu řádků (počet: %d) od řádku %d? Předchozí obsah bude obnoven.',
    'Znovu provést změnu řádků (počet: %d) od řádku %d?',
    'NOVÉ AKTUALIZACE',
    'Úprava více řádků najednou: vyberte je a použijte pravé tlačítko myši nebo Ctrl+Shift+Y. K' +
      'aždý řádek ukazuje své číslo a před uložením se zobrazí náhled před a po.',
    'Limit (výchozí 100 řádků) je v Možnosti > Předvolby.',
    'Všechny řádky se uloží v jednom průchodu a vrátí jedním krokem, i v obrovských okamžitě ot' +
      'evřených souborech.']);
  Put(alJapanese, [
    '選択した行を編集 (最大 %d 行)...',
    '一度に編集できる最大行数',
    'コピー、クリア、書き出し、AI への依頼の最大行数',
    'コピー、クリア、書き出し、AI への依頼はこの上限を共有します。編集、匿名化、結合、翻訳の上限はオプションにあります。',
    '%d 行目はここでは編集できません。%d KB を超えているか、制御文字 (NUL など) を含んでいます。何も変更されていません。',
    '選択した行の合計が %d MB を超えています。行数を減らしてください。',
    '%d 行の変更 (%d 行目から) を元に戻しますか? 以前の内容が復元されます。',
    '%d 行の変更 (%d 行目から) をやり直しますか?',
    '最近の更新',
    '複数行をまとめて編集: 行を選択し、右クリックメニューまたは Ctrl+Shift+Y を使います。各行に行番号が表示され、保存前に変更前後のプレビューが出ます。',
    '上限 (既定は 100 行) は [オプション] > [設定] で変更できます。',
    '即時に開いた巨大なファイルでも、すべての行を一度の処理で保存し、一回の操作で元に戻せます。']);
  Put(alChineseSimplified, [
    '编辑所选行（最多 %d 行）...',
    '一次可编辑的最大行数',
    '复制、清除、导出或询问 AI 的最大行数',
    '复制、清除、导出和询问 AI 共用此上限。编辑、脱敏、合并和翻译的上限在选项中单独设置。',
    '第 %d 行无法在此编辑：长度超过 %d KB，或包含控制字符（如 NUL）。未做任何更改。',
    '所选行合计超过 %d MB。请减少所选行数。',
    '撤销对 %d 行的更改（从第 %d 行开始）？将恢复先前的内容。',
    '重做对 %d 行的更改（从第 %d 行开始）？',
    '近期更新',
    '一次编辑多行：选中后使用右键菜单或 Ctrl+Shift+Y。每行都显示行号，保存前会显示修改前后的预览。',
    '上限（默认 100 行）可在“选项 > 首选项”中设置。',
    '所有行一次写入，并可一步撤销，即时打开的超大文件也是如此。']);
  Put(alChineseTraditional, [
    '編輯所選列（最多 %d 列）...',
    '一次可編輯的最大列數',
    '複製、清除、匯出或詢問 AI 的最大列數',
    '複製、清除、匯出和詢問 AI 共用此上限。編輯、去識別化、合併和翻譯的上限在選項中單獨設定。',
    '第 %d 列無法在此編輯：長度超過 %d KB，或包含控制字元（如 NUL）。未做任何變更。',
    '所選列合計超過 %d MB。請減少所選列數。',
    '復原對 %d 列的變更（從第 %d 列開始）？將還原先前的內容。',
    '重做對 %d 列的變更（從第 %d 列開始）？',
    '近期更新',
    '一次編輯多列：選取後使用右鍵選單或 Ctrl+Shift+Y。每一列都顯示列號，儲存前會顯示變更前後的預覽。',
    '上限（預設 100 列）可在「選項 > 偏好設定」中調整。',
    '所有列一次寫入，並可一步復原，即時開啟的超大檔案也是如此。']);
  Put(alArabic, [
    'تحرير الأسطر المحددة (حتى %d)...',
    'الحد الأقصى للأسطر التي تُحرَّر معًا',
    'الحد الأقصى للأسطر للنسخ أو المسح أو التصدير أو سؤال الذكاء الاصطناعي',
    'يشترك النسخ والمسح والتصدير وسؤال الذكاء الاصطناعي في هذا الحد. وللتحرير وإخفاء الهوية وال' +
      'دمج والترجمة حدود خاصة في الخيارات.',
    'لا يمكن تحرير السطر %d هنا: طوله يتجاوز %d كيلوبايت أو يحتوي على أحرف تحكم (مثل NUL). لم ي' +
      'تغير شيء.',
    'يتجاوز مجموع الأسطر المحددة %d ميغابايت. حدد أسطرًا أقل.',
    'هل تريد التراجع عن تغيير %d من الأسطر بدءًا من السطر %d؟ سيُستعاد المحتوى السابق.',
    'هل تريد إعادة تغيير %d من الأسطر بدءًا من السطر %d؟',
    'التحديثات الأخيرة',
    'تحرير عدة أسطر معًا: حددها ثم استخدم زر الفأرة الأيمن أو Ctrl+Shift+Y. يظهر رقم كل سطر بجا' +
      'نبه، وتظهر معاينة قبل/بعد قبل الحفظ.',
    'الحد (100 سطر افتراضيًا) موجود في الخيارات > التفضيلات.',
    'تُحفظ كل الأسطر دفعة واحدة مع تراجع واحد، حتى في الملفات الضخمة المفتوحة فورًا.']);
  Put(alHebrew, [
    'עריכת השורות שנבחרו (עד %d)...',
    'מספר השורות המרבי לעריכה בבת אחת',
    'מספר השורות המרבי להעתקה, ניקוי, ייצוא או שאלה ל-AI',
    'העתקה, ניקוי, ייצוא ושאלה ל-AI חולקים מגבלה זו. לעריכה, להתממה, למיזוג ולתרגום יש מגבלות מ' +
      'שלהם באפשרויות.',
    'לא ניתן לערוך כאן את שורה %d: היא ארוכה מ-%d KB או מכילה תווי בקרה (כגון NUL). דבר לא השתנ' +
      'ה.',
    'השורות שנבחרו מסתכמות ביותר מ-%d MB. בחרו פחות שורות.',
    'לבטל את השינוי ב-%d שורות, החל משורה %d? התוכן הקודם ישוחזר.',
    'לבצע שוב את השינוי ב-%d שורות, החל משורה %d?',
    'עדכונים אחרונים',
    'עריכת כמה שורות בבת אחת: בחרו אותן והשתמשו בלחצן הימני בעכבר או ב-Ctrl+Shift+Y. ליד כל שור' +
      'ה מופיע מספרה, ולפני השמירה מוצגת תצוגה מקדימה של לפני ואחרי.',
    'המגבלה (100 שורות כברירת מחדל) נמצאת באפשרויות > העדפות.',
    'כל השורות נשמרות במעבר אחד, עם ביטול אחד, גם בקבצי ענק שנפתחו מיידית.']);
  Put(alHindi, [
    'चुनी गई पंक्तियाँ संपादित करें (अधिकतम %d)...',
    'एक साथ संपादित करने के लिए अधिकतम पंक्तियाँ',
    'कॉपी, साफ़, निर्यात या AI से पूछने के लिए अधिकतम पंक्तियाँ',
    'कॉपी, साफ़, निर्यात और AI से पूछें इसी सीमा का उपयोग करते हैं। संपादन, अनामीकरण, मर्ज और अ' +
      'नुवाद की अपनी सीमाएँ विकल्प में हैं।',
    'पंक्ति %d यहाँ संपादित नहीं की जा सकती: यह %d KB से लंबी है या इसमें नियंत्रण वर्ण (जैसे N' +
      'UL) हैं। कुछ भी नहीं बदला गया।',
    'चुनी गई पंक्तियाँ कुल %d MB से अधिक हैं। कम पंक्तियाँ चुनें।',
    '%d पंक्ति(यों) का बदलाव, पंक्ति %d से शुरू, पूर्ववत करें? पिछली सामग्री बहाल की जाएगी।',
    '%d पंक्ति(यों) का बदलाव, पंक्ति %d से शुरू, फिर से करें?',
    'हाल के अपडेट',
    'एक साथ कई पंक्तियाँ संपादित करें: उन्हें चुनें और दायाँ-क्लिक मेनू या Ctrl+Shift+Y का उपयो' +
      'ग करें। हर पंक्ति के पास उसकी संख्या दिखती है, और सहेजने से पहले पहले/बाद का पूर्वावलोकन आ' +
      'ता है।',
    'सीमा (डिफ़ॉल्ट 100 पंक्तियाँ) विकल्प > प्राथमिकताएँ में है।',
    'सभी पंक्तियाँ एक ही बार में सहेजी जाती हैं और एक ही चरण में पूर्ववत होती हैं, तुरंत खोली ग' +
      'ई विशाल फ़ाइलों में भी।']);
  Put(alRussian, [
    'Изменить выбранные строки (до %d)...',
    'Максимум строк для одновременного изменения',
    'Максимум строк для копирования, очистки, экспорта или вопроса ИИ',
    'Копирование, очистка, экспорт и вопрос ИИ используют этот предел. У изменения, обезличиван' +
      'ия, объединения и перевода свои пределы в параметрах.',
    'Строку %d нельзя изменить здесь: она длиннее %d КБ или содержит управляющие символы (напри' +
      'мер, NUL). Ничего не изменено.',
    'Общий размер выбранных строк больше %d МБ. Выберите меньше строк.',
    'Отменить изменение строк (количество: %d), начиная со строки %d? Прежнее содержимое будет ' +
      'восстановлено.',
    'Повторить изменение строк (количество: %d), начиная со строки %d?',
    'НЕДАВНИЕ ОБНОВЛЕНИЯ',
    'Изменение нескольких строк сразу: выберите их и используйте правую кнопку мыши или Ctrl+Sh' +
      'ift+Y. Рядом с каждой строкой виден её номер, а перед сохранением показывается просмотр «д' +
      'о и после».',
    'Предел (по умолчанию 100 строк) задаётся в меню «Параметры > Настройки».',
    'Все строки сохраняются за один проход и отменяются одним шагом, в том числе в огромных мгн' +
      'овенно открытых файлах.']);
  Put(alKorean, [
    '선택한 줄 편집(최대 %d줄)...',
    '한 번에 편집할 수 있는 최대 줄 수',
    '복사, 지우기, 내보내기 또는 AI 질문의 최대 줄 수',
    '복사, 지우기, 내보내기, AI에게 묻기는 이 제한을 함께 사용합니다. 편집, 익명화, 병합, 번역의 제한은 옵션에 따로 있습니다.',
    '%d번 줄은 여기에서 편집할 수 없습니다. %dKB보다 길거나 제어 문자(예: NUL)가 있습니다. 변경된 내용은 없습니다.',
    '선택한 줄의 합계가 %dMB를 넘습니다. 더 적은 줄을 선택하세요.',
    '%d개 줄의 변경(%d번 줄부터)을 실행 취소할까요? 이전 내용이 복원됩니다.',
    '%d개 줄의 변경(%d번 줄부터)을 다시 실행할까요?',
    '최근 업데이트',
    '여러 줄을 한 번에 편집: 줄을 선택하고 마우스 오른쪽 단추 메뉴나 Ctrl+Shift+Y를 사용하세요. 각 줄에 줄 번호가 표시되고, 저장 전에 변경 전후 미리' +
      ' 보기가 나타납니다.',
    '제한(기본값 100줄)은 옵션 > 기본 설정에 있습니다.',
    '즉시 연 초대형 파일에서도 모든 줄을 한 번에 저장하고 한 번에 실행 취소합니다.']);
  Put(alDutch, [
    'Geselecteerde regels bewerken (max. %d)...',
    'Maximumaantal regels om tegelijk te bewerken',
    'Maximumaantal regels om te kopiëren, wissen, exporteren of aan AI te vragen',
    'Kopiëren, wissen, exporteren en AI vragen delen deze limiet. Bewerken, anonimiseren, samen' +
      'voegen en vertalen hebben eigen limieten in Opties.',
    'Regel %d kan hier niet worden bewerkt: de regel is langer dan %d KB of bevat besturingstek' +
      'ens (zoals NUL). Er is niets gewijzigd.',
    'De geselecteerde regels zijn samen groter dan %d MB. Selecteer minder regels.',
    'De wijziging van %d regel(s) vanaf regel %d ongedaan maken? De vorige inhoud wordt herstel' +
      'd.',
    'De wijziging van %d regel(s) vanaf regel %d opnieuw uitvoeren?',
    'RECENTE UPDATES',
    'Meerdere regels tegelijk bewerken: selecteer ze en gebruik de rechtermuisknop of Ctrl+Shif' +
      't+Y. Elke regel toont het regelnummer en vóór het opslaan verschijnt een voorbeeld van voo' +
      'r en na.',
    'De limiet (standaard 100 regels) staat in Opties > Voorkeuren.',
    'Alle regels worden in één keer opgeslagen en in één stap ongedaan gemaakt, ook in enorme, ' +
      'direct geopende bestanden.']);
  Put(alTurkish, [
    'Seçili satırları düzenle (en fazla %d)...',
    'Bir kerede düzenlenecek en fazla satır',
    'Kopyala, temizle, dışa aktar, yapay zekâya sor: en fazla satır',
    'Kopyalama, temizleme, dışa aktarma ve yapay zekâya sorma bu sınırı paylaşır. Düzenleme, an' +
      'onimleştirme, birleştirme ve çevirinin Seçenekler''de kendi sınırları vardır.',
    '%d. satır burada düzenlenemez: %d KB''den uzun veya denetim karakterleri (NUL gibi) içeriyo' +
      'r. Hiçbir şey değiştirilmedi.',
    'Seçili satırların toplamı %d MB''yi aşıyor. Daha az satır seçin.',
    '%d satırdaki değişiklik (%d. satırdan başlayarak) geri alınsın mı? Önceki içerik geri yükl' +
      'enecek.',
    '%d satırdaki değişiklik (%d. satırdan başlayarak) yinelensin mi?',
    'SON GÜNCELLEMELER',
    'Birden çok satırı bir kerede düzenleyin: satırları seçip sağ tıklama menüsünü veya Ctrl+Sh' +
      'ift+Y''yi kullanın. Her satırın numarası yanında görünür ve kaydetmeden önce öncesi/sonrası' +
      ' önizlemesi gösterilir.',
    'Sınır (varsayılan 100 satır) Seçenekler > Tercihler''dedir.',
    'Tüm satırlar tek geçişte kaydedilir ve tek adımda geri alınır; anında açılan dev dosyalard' +
      'a da böyledir.']);
  Put(alUkrainian, [
    'Редагувати вибрані рядки (до %d)...',
    'Максимум рядків для одночасного редагування',
    'Максимум рядків для копіювання, очищення, експорту або запитання до ШІ',
    'Копіювання, очищення, експорт і запитання до ШІ використовують цю межу. Редагування, знеос' +
      'облення, об''єднання та переклад мають власні межі в параметрах.',
    'Рядок %d не можна редагувати тут: він довший за %d КБ або містить керівні символи (наприкл' +
      'ад, NUL). Нічого не змінено.',
    'Загальний розмір вибраних рядків перевищує %d МБ. Виберіть менше рядків.',
    'Скасувати зміну рядків (кількість: %d), починаючи з рядка %d? Попередній вміст буде віднов' +
      'лено.',
    'Повторити зміну рядків (кількість: %d), починаючи з рядка %d?',
    'ОСТАННІ ОНОВЛЕННЯ',
    'Редагування кількох рядків одразу: виберіть їх і скористайтеся правою кнопкою миші або Ctr' +
      'l+Shift+Y. Біля кожного рядка видно його номер, а перед збереженням показується перегляд «' +
      'до і після».',
    'Межа (типово 100 рядків) задається в меню «Параметри > Налаштування».',
    'Усі рядки зберігаються за один прохід і скасовуються одним кроком, зокрема у величезних ми' +
      'ттєво відкритих файлах.']);
  Put(alThai, [
    'แก้ไขบรรทัดที่เลือก (สูงสุด %d)...',
    'จำนวนบรรทัดสูงสุดที่แก้ไขพร้อมกัน',
    'จำนวนบรรทัดสูงสุดสำหรับคัดลอก ล้าง ส่งออก หรือถาม AI',
    'คัดลอก ล้าง ส่งออก และถาม AI ใช้ขีดจำกัดนี้ร่วมกัน ส่วนแก้ไข ปกปิดข้อมูล รวม และแปล มีขีดจ' +
      'ำกัดของตนเองในตัวเลือก',
    'ไม่สามารถแก้ไขบรรทัด %d ที่นี่ได้ เพราะยาวกว่า %d KB หรือมีอักขระควบคุม (เช่น NUL) ไม่มีกา' +
      'รเปลี่ยนแปลงใด ๆ',
    'บรรทัดที่เลือกมีขนาดรวมเกิน %d MB โปรดเลือกบรรทัดให้น้อยลง',
    'เลิกทำการเปลี่ยนแปลง %d บรรทัด เริ่มจากบรรทัด %d หรือไม่ เนื้อหาเดิมจะถูกคืนค่า',
    'ทำซ้ำการเปลี่ยนแปลง %d บรรทัด เริ่มจากบรรทัด %d หรือไม่',
    'อัปเดตล่าสุด',
    'แก้ไขหลายบรรทัดพร้อมกัน: เลือกบรรทัดแล้วใช้เมนูคลิกขวาหรือ Ctrl+Shift+Y แต่ละแถวแสดงหมายเล' +
      'ขบรรทัด และมีตัวอย่างก่อน/หลังก่อนบันทึก',
    'ขีดจำกัด (ค่าเริ่มต้น 100 บรรทัด) อยู่ในตัวเลือก > การตั้งค่า',
    'ทุกบรรทัดบันทึกในครั้งเดียวและเลิกทำได้ในขั้นตอนเดียว รวมถึงไฟล์ขนาดใหญ่มากที่เปิดแบบทันที']);
  Put(alGreek, [
    'Επεξεργασία επιλεγμένων γραμμών (έως %d)...',
    'Μέγιστες γραμμές για ταυτόχρονη επεξεργασία',
    'Μέγιστες γραμμές για αντιγραφή, εκκαθάριση, εξαγωγή ή ερώτηση στην AI',
    'Η αντιγραφή, η εκκαθάριση, η εξαγωγή και η ερώτηση στην AI μοιράζονται αυτό το όριο. Η επε' +
      'ξεργασία, η ανωνυμοποίηση, η συγχώνευση και η μετάφραση έχουν δικά τους όρια στις Επιλογές' +
      '.',
    'Η γραμμή %d δεν μπορεί να υποστεί επεξεργασία εδώ: ξεπερνά τα %d KB ή έχει χαρακτήρες ελέγ' +
      'χου (όπως NUL). Δεν άλλαξε τίποτα.',
    'Οι επιλεγμένες γραμμές ξεπερνούν συνολικά τα %d MB. Επιλέξτε λιγότερες γραμμές.',
    'Αναίρεση της αλλαγής σε %d γραμμή(ές), από τη γραμμή %d; Το προηγούμενο περιεχόμενο θα επα' +
      'νέλθει.',
    'Επανάληψη της αλλαγής σε %d γραμμή(ές), από τη γραμμή %d;',
    'ΠΡΟΣΦΑΤΕΣ ΕΝΗΜΕΡΩΣΕΙΣ',
    'Επεξεργασία πολλών γραμμών μαζί: επιλέξτε τις και χρησιμοποιήστε το δεξί κλικ ή Ctrl+Shift' +
      '+Y. Δίπλα σε κάθε γραμμή φαίνεται ο αριθμός της και πριν από την αποθήκευση εμφανίζεται πρ' +
      'οεπισκόπηση πριν/μετά.',
    'Το όριο (100 γραμμές από προεπιλογή) βρίσκεται στις Επιλογές > Προτιμήσεις.',
    'Όλες οι γραμμές αποθηκεύονται με ένα πέρασμα και αναιρούνται με ένα βήμα, ακόμη και σε τερ' +
      'άστια αρχεία που ανοίγουν άμεσα.']);
  Put(alNorwegian, [
    'Rediger valgte linjer (opptil %d)...',
    'Maks antall linjer som redigeres samtidig',
    'Maks antall linjer å kopiere, tømme, eksportere eller spørre AI om',
    'Kopier, tøm, eksporter og Spør AI deler denne grensen. Redigering, anonymisering, sammensl' +
      'åing og oversettelse har egne grenser i Alternativer.',
    'Linje %d kan ikke redigeres her: den er lengre enn %d kB eller har kontrolltegn (som NUL).' +
      ' Ingenting ble endret.',
    'De valgte linjene er til sammen større enn %d MB. Velg færre linjer.',
    'Angre endringen av %d linje(r) fra linje %d? Det forrige innholdet gjenopprettes.',
    'Gjøre om endringen av %d linje(r) fra linje %d?',
    'NYLIGE OPPDATERINGER',
    'Rediger flere linjer samtidig: velg dem og bruk høyreklikkmenyen eller Ctrl+Shift+Y. Hver ' +
      'rad viser linjenummeret, og en forhåndsvisning av før og etter vises før lagring.',
    'Grensen (100 linjer som standard) er i Alternativer > Innstillinger.',
    'Alle linjene lagres i én omgang og angres i ett trinn, også i enorme filer som åpnes umidd' +
      'elbart.']);
  Put(alSwedish, [
    'Redigera markerade rader (högst %d)...',
    'Högsta antal rader att redigera samtidigt',
    'Högsta antal rader att kopiera, rensa, exportera eller fråga AI om',
    'Kopiera, rensa, exportera och Fråga AI delar den här gränsen. Redigering, anonymisering, s' +
      'ammanslagning och översättning har egna gränser i Alternativ.',
    'Rad %d kan inte redigeras här: den är längre än %d kB eller har styrtecken (till exempel N' +
      'UL). Inget ändrades.',
    'De markerade raderna är tillsammans större än %d MB. Markera färre rader.',
    'Ångra ändringen av %d rad(er) från rad %d? Det tidigare innehållet återställs.',
    'Göra om ändringen av %d rad(er) från rad %d?',
    'SENASTE UPPDATERINGAR',
    'Redigera flera rader samtidigt: markera dem och använd högerklicksmenyn eller Ctrl+Shift+Y' +
      '. Varje rad visar sitt radnummer, och en förhandsvisning av före och efter visas innan du ' +
      'sparar.',
    'Gränsen (100 rader som standard) finns i Alternativ > Inställningar.',
    'Alla rader sparas i ett svep och ångras i ett steg, även i enorma filer som öppnas direkt.']);
  Put(alDanish, [
    'Rediger markerede linjer (op til %d)...',
    'Maks. antal linjer, der redigeres på én gang',
    'Maks. antal linjer at kopiere, rydde, eksportere eller spørge AI om',
    'Kopiér, ryd, eksportér og Spørg AI deler denne grænse. Redigering, anonymisering, fletning' +
      ' og oversættelse har egne grænser i Indstillinger.',
    'Linje %d kan ikke redigeres her: den er længere end %d kB eller har kontroltegn (f.eks. NU' +
      'L). Intet blev ændret.',
    'De markerede linjer fylder tilsammen mere end %d MB. Markér færre linjer.',
    'Fortryd ændringen af %d linje(r) fra linje %d? Det tidligere indhold gendannes.',
    'Gentag ændringen af %d linje(r) fra linje %d?',
    'SENESTE OPDATERINGER',
    'Rediger flere linjer på én gang: markér dem, og brug højrekliksmenuen eller Ctrl+Shift+Y. ' +
      'Hver række viser sit linjenummer, og en forhåndsvisning af før og efter vises, før der gem' +
      'mes.',
    'Grænsen (100 linjer som standard) findes i Indstillinger > Præferencer.',
    'Alle linjer gemmes i én omgang og fortrydes i ét trin, også i enorme filer, der åbnes øjeb' +
      'likkeligt.']);
  Put(alIcelandic, [
    'Breyta völdum línum (allt að %d)...',
    'Hámarksfjöldi lína sem breyta má í einu',
    'Hámarksfjöldi lína til að afrita, hreinsa, flytja út eða spyrja gervigreind',
    'Afritun, hreinsun, útflutningur og spurning til gervigreindar deila þessum mörkum. Breytin' +
      'gar, nafnleynd, sameining og þýðing hafa eigin mörk í valkostum.',
    'Ekki er hægt að breyta línu %d hér: hún er lengri en %d KB eða inniheldur stýristafi (t.d.' +
      ' NUL). Engu var breytt.',
    'Valdar línur eru samtals stærri en %d MB. Veldu færri línur.',
    'Afturkalla breytingu á %d línu(m) frá línu %d? Fyrra innihald verður endurheimt.',
    'Endurtaka breytingu á %d línu(m) frá línu %d?',
    'NÝLEGAR UPPFÆRSLUR',
    'Breyta mörgum línum í einu: veldu þær og notaðu hægrismelli eða Ctrl+Shift+Y. Línunúmer sé' +
      'st við hverja línu og forskoðun á fyrir og eftir birtist áður en vistað er.',
    'Mörkin (100 línur sjálfgefið) eru í Valkostir > Kjörstillingar.',
    'Allar línur eru vistaðar í einni umferð og afturkallaðar í einu skrefi, einnig í risastóru' +
      'm skrám sem opnast samstundis.']);
  Put(alFinnish, [
    'Muokkaa valittuja rivejä (enintään %d)...',
    'Kerralla muokattavien rivien enimmäismäärä',
    'Kopioi, tyhjennä, vie, kysy tekoälyltä: rivejä enintään',
    'Kopiointi, tyhjennys, vienti ja tekoälyltä kysyminen käyttävät tätä rajaa. Muokkauksella, ' +
      'anonymisoinnilla, yhdistämisellä ja kääntämisellä on omat rajansa asetuksissa.',
    'Riviä %d ei voi muokata tässä: se on pidempi kuin %d kt tai sisältää ohjausmerkkejä (kuten' +
      ' NUL). Mitään ei muutettu.',
    'Valittujen rivien yhteiskoko on yli %d Mt. Valitse vähemmän rivejä.',
    'Kumotaanko muutos: rivejä %d, alkaen riviltä %d? Edellinen sisältö palautetaan.',
    'Tehdäänkö muutos uudelleen: rivejä %d, alkaen riviltä %d?',
    'VIIMEISIMMÄT PÄIVITYKSET',
    'Muokkaa useita rivejä kerralla: valitse rivit ja käytä hiiren kakkospainiketta tai näppäim' +
      'iä Ctrl+Shift+Y. Jokaisen rivin vieressä näkyy sen numero, ja ennen tallennusta näytetään ' +
      'esikatselu ennen ja jälkeen.',
    'Raja (oletuksena 100 riviä) on kohdassa Asetukset > Määritykset.',
    'Kaikki rivit tallennetaan yhdellä kertaa ja kumotaan yhdellä askeleella, myös valtavissa h' +
      'eti avatuissa tiedostoissa.']);
  Put(alVietnamese, [
    'Sửa các dòng đã chọn (tối đa %d)...',
    'Số dòng tối đa được sửa cùng lúc',
    'Số dòng tối đa để sao chép, xóa nội dung, xuất hoặc hỏi AI',
    'Sao chép, xóa nội dung, xuất và Hỏi AI dùng chung giới hạn này. Sửa, ẩn danh, gộp và dịch ' +
      'có giới hạn riêng trong Tùy chọn.',
    'Không thể sửa dòng %d tại đây: dòng dài hơn %d KB hoặc có ký tự điều khiển (như NUL). Khôn' +
      'g có gì thay đổi.',
    'Tổng dung lượng các dòng đã chọn vượt quá %d MB. Hãy chọn ít dòng hơn.',
    'Hoàn tác thay đổi trên %d dòng, bắt đầu từ dòng %d? Nội dung trước đó sẽ được khôi phục.',
    'Làm lại thay đổi trên %d dòng, bắt đầu từ dòng %d?',
    'CẬP NHẬT GẦN ĐÂY',
    'Sửa nhiều dòng cùng lúc: chọn các dòng rồi dùng menu chuột phải hoặc Ctrl+Shift+Y. Mỗi hàn' +
      'g hiển thị số dòng, và bản xem trước trước/sau hiện ra trước khi lưu.',
    'Giới hạn (mặc định 100 dòng) nằm trong Tùy chọn > Tùy chỉnh.',
    'Tất cả các dòng được lưu trong một lượt và hoàn tác bằng một bước, kể cả với tệp khổng lồ ' +
      'được mở tức thì.']);
end;

end.
