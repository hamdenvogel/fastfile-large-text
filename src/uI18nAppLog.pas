unit uI18nAppLog;

{ Textos das mensagens de erro padronizadas, do log comum e da ajuda sobre eles, nos 30 idiomas. }

interface

uses
  uI18nFileFormat;

procedure AddAppLogTexts(const APut: TFFmtPut);

implementation

uses
  uI18n;

const
  cKeys: array[0..19] of string = (
    'Err.Generic',
    'Err.NotFound',
    'Err.Denied',
    'Err.InUse',
    'Err.DiskFull',
    'Err.Network',
    'Err.Memory',
    'Err.ReadWrite',
    'Err.SeeLog: %s %s',
    'Err.Config: %s',
    'AppLog.AllAreas',
    'AppLog.Area',
    'AppLog.Problems',
    'AppLog.HelpLog: %s',
    'AppLog.HelpWait',
    'AppLog.HelpConfig',
    'App.AlreadyRunning',
    'Edit.LineTooLong',
    'Find.NeedCase',
    'test');

procedure AddAppLogTexts(const APut: TFFmtPut);

  procedure Put(ALang: TAppLanguage; const ATexts: array of string);
  var
    I: Integer;
  begin
    for I := 0 to High(cKeys) do APut(ALang, cKeys[I], ATexts[I]);
  end;

begin
  Put(alEnglish, [
    'The operation could not be completed.',
    'The file or folder was not found.',
    'Access denied. Check the permissions of the file or folder.',
    'The file is in use by another program. Close it there and try again.',
    'There is not enough free space on the disk.',
    'The network location is not available.',
    'There is not enough memory for this operation.',
    'The file could not be read or written.',
    'Details: %s > %s.',
    'Some settings files could not be created in the program folder: %s. The default values are in use.',
    'All tabs and windows',
    'Tab or window',
    'Only warnings and errors',
    '%s shows what was done in this session, by tab or window, and the details of each error. The content of the fi' +
      'les is never recorded.',
    'While a task is running, the other commands wait. The window can still be moved and minimized, and Cancel or E' +
      'sc stops the task.',
    'If a settings file is missing, it is created again with the default values.',
    'FastFile is already running.',
    'This line is too long to edit here.',
    'In this file, search works only with Match case turned on. Turn it on and try again.',
    'test']);
  Put(alPortuguese, [
    'Não foi possível concluir a operação.',
    'O arquivo ou a pasta não foi encontrado.',
    'Acesso negado. Verifique as permissões do arquivo ou da pasta.',
    'O arquivo está em uso por outro programa. Feche-o lá e tente de novo.',
    'Não há espaço livre suficiente no disco.',
    'O local de rede não está disponível.',
    'Não há memória suficiente para esta operação.',
    'Não foi possível ler ou gravar o arquivo.',
    'Detalhes: %s > %s.',
    'Alguns arquivos de configuração não puderam ser criados na pasta do programa: %s. Os valores padrão estão' +
      ' em uso.',
    'Todas as abas e janelas',
    'Aba ou janela',
    'Somente avisos e erros',
    '%s mostra o que foi feito nesta sessão, por aba ou janela, e os detalhes de cada erro. O conteúdo dos arquiv' +
      'os nunca é registrado.',
    'Enquanto uma tarefa está em andamento, os outros comandos esperam. A janela ainda pode ser movida e minimizad' +
      'a, e Cancelar ou Esc interrompe a tarefa.',
    'Se um arquivo de configuração não existir, ele é criado de novo com os valores padrão.',
    'O FastFile já está em execução.',
    'Esta linha é longa demais para ser editada aqui.',
    'Neste arquivo, a busca só funciona com a opção de diferenciar maiúsculas ligada. Ligue-a e tente de novo.',
    'teste']);
  Put(alSpanish, [
    'No se pudo completar la operación.',
    'No se encontró el archivo o la carpeta.',
    'Acceso denegado. Compruebe los permisos del archivo o de la carpeta.',
    'Otro programa está usando el archivo. Ciérrelo allí e inténtelo de nuevo.',
    'No hay suficiente espacio libre en el disco.',
    'La ubicación de red no está disponible.',
    'No hay memoria suficiente para esta operación.',
    'No se pudo leer o escribir el archivo.',
    'Detalles: %s > %s.',
    'Algunos archivos de configuración no se pudieron crear en la carpeta del programa: %s. Se usan los valores pr' +
      'edeterminados.',
    'Todas las pestañas y ventanas',
    'Pestaña o ventana',
    'Solo avisos y errores',
    '%s muestra lo que se hizo en esta sesión, por pestaña o ventana, y los detalles de cada error. El contenido ' +
      'de los archivos nunca se registra.',
    'Mientras se ejecuta una tarea, los demás comandos esperan. La ventana se puede mover y minimizar, y Cancelar ' +
      'o Esc detiene la tarea.',
    'Si falta un archivo de configuración, se crea de nuevo con los valores predeterminados.',
    'FastFile ya se está ejecutando.',
    'Esta línea es demasiado larga para editarla aquí.',
    'En este archivo, la búsqueda solo funciona distinguiendo mayúsculas y minúsculas. Active esa opción e inténtelo de nuevo.',
    'prueba']);
  Put(alFrench, [
    'L''opération n''a pas pu être terminée.',
    'Le fichier ou le dossier est introuvable.',
    'Accès refusé. Vérifiez les autorisations du fichier ou du dossier.',
    'Le fichier est utilisé par un autre programme. Fermez-le, puis réessayez.',
    'Il n''y a pas assez d''espace libre sur le disque.',
    'L''emplacement réseau n''est pas disponible.',
    'Il n''y a pas assez de mémoire pour cette opération.',
    'Le fichier n''a pas pu être lu ou écrit.',
    'Détails : %s > %s.',
    'Certains fichiers de configuration n''ont pas pu être créés dans le dossier du programme : %s. Les valeurs p' +
      'ar défaut sont utilisées.',
    'Tous les onglets et fenêtres',
    'Onglet ou fenêtre',
    'Seulement les avertissements et les erreurs',
    '%s montre ce qui a été fait dans cette session, par onglet ou fenêtre, et les détails de chaque erreur. Le' +
      ' contenu des fichiers n''est jamais enregistré.',
    'Pendant une tâche, les autres commandes attendent. La fenêtre peut être déplacée et réduite, et Annuler ' +
      'ou Échap arrête la tâche.',
    'Si un fichier de configuration manque, il est recréé avec les valeurs par défaut.',
    'FastFile est déjà en cours d''exécution.',
    'Cette ligne est trop longue pour être modifiée ici.',
    'Dans ce fichier, la recherche ne fonctionne qu’en respectant la casse. Activez cette option et réessayez.',
    'essai']);
  Put(alGerman, [
    'Der Vorgang konnte nicht abgeschlossen werden.',
    'Die Datei oder der Ordner wurde nicht gefunden.',
    'Zugriff verweigert. Prüfen Sie die Berechtigungen der Datei oder des Ordners.',
    'Die Datei wird von einem anderen Programm verwendet. Schließen Sie sie dort und versuchen Sie es erneut.',
    'Auf dem Datenträger ist nicht genügend Speicherplatz frei.',
    'Der Netzwerkpfad ist nicht verfügbar.',
    'Für diesen Vorgang ist nicht genügend Arbeitsspeicher vorhanden.',
    'Die Datei konnte nicht gelesen oder geschrieben werden.',
    'Details: %s > %s.',
    'Einige Einstellungsdateien konnten im Programmordner nicht erstellt werden: %s. Es gelten die Standardwerte.',
    'Alle Registerkarten und Fenster',
    'Registerkarte oder Fenster',
    'Nur Warnungen und Fehler',
    '%s zeigt, was in dieser Sitzung getan wurde, nach Registerkarte oder Fenster, und die Details jedes Fehlers. D' +
      'er Inhalt der Dateien wird nie aufgezeichnet.',
    'Während eine Aufgabe läuft, warten die anderen Befehle. Das Fenster lässt sich verschieben und minimieren, ' +
      'und Abbrechen oder Esc beendet die Aufgabe.',
    'Fehlt eine Einstellungsdatei, wird sie mit den Standardwerten neu erstellt.',
    'FastFile wird bereits ausgeführt.',
    'Diese Zeile ist zu lang, um sie hier zu bearbeiten.',
    'In dieser Datei funktioniert die Suche nur mit Beachtung der Groß-/Kleinschreibung. Aktivieren Sie diese Option und versuchen Sie es erneut.',
    'Prüfung']);
  Put(alItalian, [
    'Non è stato possibile completare l''operazione.',
    'Il file o la cartella non è stato trovato.',
    'Accesso negato. Controlla le autorizzazioni del file o della cartella.',
    'Il file è in uso da un altro programma. Chiudilo e riprova.',
    'Non c''è abbastanza spazio libero sul disco.',
    'Il percorso di rete non è disponibile.',
    'Non c''è memoria sufficiente per questa operazione.',
    'Non è stato possibile leggere o scrivere il file.',
    'Dettagli: %s > %s.',
    'Non è stato possibile creare alcuni file di configurazione nella cartella del programma: %s. Sono in uso i va' +
      'lori predefiniti.',
    'Tutte le schede e le finestre',
    'Scheda o finestra',
    'Solo avvisi ed errori',
    '%s mostra ciò che è stato fatto in questa sessione, per scheda o finestra, e i dettagli di ogni errore. Il c' +
      'ontenuto dei file non viene mai registrato.',
    'Mentre un''attività è in corso, gli altri comandi attendono. La finestra può essere spostata e ridotta a ico' +
      'na, e Annulla o Esc ferma l''attività.',
    'Se manca un file di configurazione, viene ricreato con i valori predefiniti.',
    'FastFile è già in esecuzione.',
    'Questa riga è troppo lunga per essere modificata qui.',
    'In questo file la ricerca funziona solo distinguendo maiuscole e minuscole. Attivare questa opzione e riprovare.',
    'prova']);
  Put(alPolish, [
    'Nie udało się ukończyć operacji.',
    'Nie znaleziono pliku lub folderu.',
    'Odmowa dostępu. Sprawdź uprawnienia do pliku lub folderu.',
    'Plik jest używany przez inny program. Zamknij go tam i spróbuj ponownie.',
    'Na dysku jest za mało wolnego miejsca.',
    'Lokalizacja sieciowa jest niedostępna.',
    'Za mało pamięci do wykonania tej operacji.',
    'Nie udało się odczytać lub zapisać pliku.',
    'Szczegóły: %s > %s.',
    'Nie udało się utworzyć niektórych plików ustawień w folderze programu: %s. Używane są wartości domyś' +
      'lne.',
    'Wszystkie karty i okna',
    'Karta lub okno',
    'Tylko ostrzeżenia i błędy',
    '%s pokazuje, co zrobiono w tej sesji, według karty lub okna, oraz szczegóły każdego błędu. Zawartość p' +
      'lików nigdy nie jest zapisywana.',
    'Gdy trwa zadanie, inne polecenia czekają. Okno nadal można przesuwać i minimalizować, a Anuluj lub Esc prz' +
      'erywa zadanie.',
    'Jeśli brakuje pliku ustawień, jest on tworzony ponownie z wartościami domyślnymi.',
    'FastFile jest już uruchomiony.',
    'Ten wiersz jest zbyt długi, aby go tutaj edytować.',
    'W tym pliku wyszukiwanie działa tylko z uwzględnianiem wielkości liter. Włącz tę opcję i spróbuj ponownie.',
    'sprawdzenie']);
  Put(alPortuguesePT, [
    'Não foi possível concluir a operação.',
    'O ficheiro ou a pasta não foi encontrado.',
    'Acesso negado. Verifique as permissões do ficheiro ou da pasta.',
    'O ficheiro está a ser utilizado por outro programa. Feche-o e tente novamente.',
    'Não há espaço livre suficiente no disco.',
    'A localização de rede não está disponível.',
    'Não há memória suficiente para esta operação.',
    'Não foi possível ler ou escrever o ficheiro.',
    'Detalhes: %s > %s.',
    'Não foi possível criar alguns ficheiros de configuração na pasta do programa: %s. Estão a ser usados os v' +
      'alores predefinidos.',
    'Todos os separadores e janelas',
    'Separador ou janela',
    'Apenas avisos e erros',
    '%s mostra o que foi feito nesta sessão, por separador ou janela, e os detalhes de cada erro. O conteúdo dos ' +
      'ficheiros nunca é registado.',
    'Enquanto uma tarefa está em curso, os outros comandos aguardam. A janela pode ser movida e minimizada, e Canc' +
      'elar ou Esc interrompe a tarefa.',
    'Se faltar um ficheiro de configuração, é criado de novo com os valores predefinidos.',
    'O FastFile já está em execução.',
    'Esta linha é demasiado longa para ser editada aqui.',
    'Neste ficheiro, a pesquisa só funciona com a opção de distinguir maiúsculas ativada. Ative-a e tente novamente.',
    'teste']);
  Put(alRomanian, [
    'Operația nu a putut fi finalizată.',
    'Fișierul sau folderul nu a fost găsit.',
    'Acces refuzat. Verificați permisiunile fișierului sau folderului.',
    'Fișierul este folosit de alt program. Închideți-l acolo și încercați din nou.',
    'Nu este suficient spațiu liber pe disc.',
    'Locația din rețea nu este disponibilă.',
    'Nu este suficientă memorie pentru această operație.',
    'Fișierul nu a putut fi citit sau scris.',
    'Detalii: %s > %s.',
    'Unele fișiere de setări nu au putut fi create în folderul programului: %s. Se folosesc valorile implicite.',
    'Toate filele și ferestrele',
    'Filă sau fereastră',
    'Doar avertismente și erori',
    '%s arată ce s-a făcut în această sesiune, pe file sau ferestre, și detaliile fiecărei erori. Conținutul' +
      ' fișierelor nu este înregistrat niciodată.',
    'Cât timp rulează o sarcină, celelalte comenzi așteaptă. Fereastra poate fi mutată și minimizată, iar A' +
      'nulare sau Esc oprește sarcina.',
    'Dacă lipsește un fișier de setări, acesta este creat din nou cu valorile implicite.',
    'FastFile rulează deja.',
    'Această linie este prea lungă pentru a fi editată aici.',
    'În acest fișier, căutarea funcționează numai cu diferențierea majusculelor. Activați această opțiune și încercați din nou.',
    'testare']);
  Put(alHungarian, [
    'A műveletet nem sikerült befejezni.',
    'A fájl vagy mappa nem található.',
    'Hozzáférés megtagadva. Ellenőrizze a fájl vagy mappa engedélyeit.',
    'A fájlt egy másik program használja. Zárja be ott, majd próbálja újra.',
    'Nincs elég szabad hely a lemezen.',
    'A hálózati hely nem érhető el.',
    'Nincs elég memória ehhez a művelethez.',
    'A fájlt nem sikerült olvasni vagy írni.',
    'Részletek: %s > %s.',
    'Néhány beállításfájlt nem sikerült létrehozni a program mappájában: %s. Az alapértelmezett értéke' +
      'k vannak érvényben.',
    'Minden lap és ablak',
    'Lap vagy ablak',
    'Csak figyelmeztetések és hibák',
    '%s: megmutatja, mi történt ebben a munkamenetben laponként vagy ablakonként, és minden hiba részleteit. ' +
      'A fájlok tartalma soha nem kerül a naplóba.',
    'Amíg egy feladat fut, a többi parancs várakozik. Az ablak továbbra is mozgatható és kis méretre állít' +
      'ható, a Mégse vagy az Esc leállítja a feladatot.',
    'Ha hiányzik egy beállításfájl, a program újra létrehozza az alapértelmezett értékekkel.',
    'A FastFile már fut.',
    'Ez a sor túl hosszú ahhoz, hogy itt szerkeszthető legyen.',
    'Ebben a fájlban a keresés csak a kis- és nagybetűk megkülönböztetésével működik. Kapcsolja be ezt a beállítást, és próbálja újra.',
    'próba']);
  Put(alCzech, [
    'Operaci se nepodařilo dokončit.',
    'Soubor nebo složka nebyla nalezena.',
    'Přístup odepřen. Zkontrolujte oprávnění souboru nebo složky.',
    'Soubor používá jiný program. Zavřete ho tam a zkuste to znovu.',
    'Na disku není dostatek volného místa.',
    'Síťové umístění není dostupné.',
    'Pro tuto operaci není dostatek paměti.',
    'Soubor se nepodařilo přečíst nebo zapsat.',
    'Podrobnosti: %s > %s.',
    'Některé soubory nastavení se nepodařilo vytvořit ve složce programu: %s. Používají se výchozí hodno' +
      'ty.',
    'Všechny karty a okna',
    'Karta nebo okno',
    'Pouze upozornění a chyby',
    '%s ukazuje, co se v této relaci provedlo, podle karty nebo okna, a podrobnosti každé chyby. Obsah souborů ' +
      'se nikdy nezaznamenává.',
    'Když běží úloha, ostatní příkazy čekají. Okno lze dál přesouvat a minimalizovat a Zrušit nebo Esc' +
      ' úlohu zastaví.',
    'Pokud soubor nastavení chybí, vytvoří se znovu s výchozími hodnotami.',
    'FastFile už běží.',
    'Tento řádek je příliš dlouhý na to, aby se zde dal upravit.',
    'V tomto souboru hledání funguje jen s rozlišováním velkých a malých písmen. Zapněte tuto možnost a zkuste to znovu.',
    'zkouška']);
  Put(alJapanese, [
    '操作を完了できませんでした。',
    'ファイルまたはフォルダーが見つかりません。',
    'アクセスが拒否されました。ファイルまたはフォルダーのアクセス許可を確認し' +
      'てください。',
    'ファイルは別のプログラムで使用中です。そちらで閉じてから、もう一度お試し' +
      'ください。',
    'ディスクの空き容量が不足しています。',
    'ネットワークの場所を利用できません。',
    'この操作に必要なメモリが不足しています。',
    'ファイルの読み取りまたは書き込みができませんでした。',
    '詳細: %s > %s。',
    'プログラムのフォルダーに作成できなかった設定ファイルがあります: %s。既定値' +
      'を使用しています。',
    'すべてのタブとウィンドウ',
    'タブまたはウィンドウ',
    '警告とエラーのみ',
    '%s では、このセッションで行った操作をタブやウィンドウごとに、また各エラー' +
      'の詳細を確認できます。ファイルの内容は記録されません。',
    '処理の実行中は、ほかのコマンドは待機します。ウィンドウの移動と最小化はで' +
      'き、キャンセルまたは Esc で処理を中止できます。',
    '設定ファイルがない場合は、既定値で作成し直されます。',
    'FastFile は既に実行中です。',
    'この行は長すぎるため、ここでは編集できません。',
    'このファイルでは、大文字と小文字を区別する場合のみ検索できます。この設定をオンにして、もう一度お試しください。',
    'テスト']);
  Put(alChineseSimplified, [
    '无法完成该操作。',
    '找不到文件或文件夹。',
    '访问被拒绝。请检查文件或文件夹的权限。',
    '文件正被其他程序使用。请在该程序中关闭后重试。',
    '磁盘可用空间不足。',
    '网络位置不可用。',
    '内存不足，无法执行此操作。',
    '无法读取或写入文件。',
    '详细信息：%s > %s。',
    '无法在程序文件夹中创建某些设置文件：%s。当前使用默认值。',
    '所有标签页和窗口',
    '标签页或窗口',
    '仅警告和错误',
    '%s 按标签页或窗口显示本次会话中执行的操作，以及每个错误的详细信息。绝不会' +
      '记录文件内容。',
    '任务运行时，其他命令会等待。窗口仍可移动和最小化，按“取消”或 Esc 可停止任' +
      '务。',
    '如果缺少设置文件，程序会用默认值重新创建。',
    'FastFile 已在运行。',
    '此行过长，无法在此处编辑。',
    '在此文件中，只有启用区分大小写时才能搜索。请启用该选项后重试。',
    '测试']);
  Put(alChineseTraditional, [
    '無法完成此操作。',
    '找不到檔案或資料夾。',
    '存取遭拒。請檢查檔案或資料夾的權限。',
    '檔案正由其他程式使用。請在該程式中關閉後再試一次。',
    '磁碟可用空間不足。',
    '網路位置無法使用。',
    '記憶體不足，無法執行此操作。',
    '無法讀取或寫入檔案。',
    '詳細資訊：%s > %s。',
    '無法在程式資料夾中建立某些設定檔：%s。目前使用預設值。',
    '所有分頁和視窗',
    '分頁或視窗',
    '僅警告和錯誤',
    '%s 依分頁或視窗顯示本次工作階段中執行的操作，以及每個錯誤的詳細資訊。絕不' +
      '會記錄檔案內容。',
    '工作執行時，其他命令會等候。視窗仍可移動和最小化，按「取消」或 Esc 可停止工' +
      '作。',
    '如果缺少設定檔，程式會以預設值重新建立。',
    'FastFile 已在執行。',
    '此行過長，無法在此處編輯。',
    '在此檔案中，只有啟用區分大小寫時才能搜尋。請啟用該選項後再試一次。',
    '測試']);
  Put(alArabic, [
    'تعذر إكمال العملية.',
    'لم يتم العثور على الملف أو المجلد.',
    'تم رفض الوصول. تحقق من أذونات الملف أو المجلد.',
    'الملف قيد الاستخدام في برنامج آخر. أغلقه هناك ثم حاول مرة أخر' +
      'ى.',
    'لا توجد مساحة خالية كافية على القرص.',
    'موقع الشبكة غير متاح.',
    'لا توجد ذاكرة كافية لهذه العملية.',
    'تعذرت قراءة الملف أو الكتابة فيه.',
    'التفاصيل: %s > %s.',
    'تعذر إنشاء بعض ملفات الإعدادات في مجلد البرنامج: %s. القيم الا' +
      'فتراضية مستخدمة الآن.',
    'كل علامات التبويب والنوافذ',
    'علامة التبويب أو النافذة',
    'التحذيرات والأخطاء فقط',
    'يعرض %s ما تم في هذه الجلسة حسب علامة التبويب أو النافذة، وتفا' +
      'صيل كل خطأ. لا يُسجَّل محتوى الملفات أبدًا.',
    'أثناء تنفيذ مهمة، تنتظر الأوامر الأخرى. يمكن تحريك النافذة و' +
      'تصغيرها، ويوقف زر الإلغاء أو Esc المهمة.',
    'إذا كان ملف إعدادات مفقودًا، فسيُنشأ من جديد بالقيم الافترا' +
      'ضية.',
    'FastFile قيد التشغيل بالفعل.',
    'هذا السطر أطول من أن يُحرَّر هنا.',
    'في هذا الملف، لا يعمل البحث إلا مع مطابقة حالة الأحرف. فعّل هذا الخيار وحاول مرة أخرى.',
    'اختبار']);
  Put(alHebrew, [
    'לא ניתן היה להשלים את הפעולה.',
    'הקובץ או התיקייה לא נמצאו.',
    'הגישה נדחתה. בדוק את ההרשאות של הקובץ או התיקייה.',
    'הקובץ נמצא בשימוש בתוכנית אחרת. סגור אותו שם ונסה שוב.',
    'אין מספיק שטח פנוי בדיסק.',
    'מיקום הרשת אינו זמין.',
    'אין מספיק זיכרון לפעולה זו.',
    'לא ניתן היה לקרוא את הקובץ או לכתוב בו.',
    'פרטים: %s > %s.',
    'לא ניתן היה ליצור חלק מקובצי ההגדרות בתיקיית התוכנית: %s. נעשה' +
      ' שימוש בערכי ברירת המחדל.',
    'כל הכרטיסיות והחלונות',
    'כרטיסייה או חלון',
    'רק אזהרות ושגיאות',
    '%s מציג מה נעשה בהפעלה זו, לפי כרטיסייה או חלון, ואת הפרטים של ' +
      'כל שגיאה. תוכן הקבצים לעולם אינו נרשם.',
    'בזמן שמשימה פועלת, שאר הפקודות ממתינות. עדיין אפשר להזיז ולמ' +
      'זער את החלון, וביטול או Esc עוצרים את המשימה.',
    'אם חסר קובץ הגדרות, הוא נוצר מחדש עם ערכי ברירת המחדל.',
    'FastFile כבר פועל.',
    'השורה הזו ארוכה מדי לעריכה כאן.',
    'בקובץ זה החיפוש פועל רק עם הבחנה בין אותיות גדולות לקטנות. יש להפעיל אפשרות זו ולנסות שוב.',
    'בדיקה']);
  Put(alHindi, [
    'कार्रवाई पूरी नहीं हो सकी।',
    'फ़ाइल या फ़ोल्डर नहीं मिला।',
    'पहुँच अस्वीकृत। फ़ाइल या फ़ोल्डर की अनुम' +
      'तियाँ जाँचें।',
    'फ़ाइल किसी दूसरे प्रोग्राम में उपयोग हो र' +
      'ही है। उसे वहाँ बंद करके फिर से प्रयास करे' +
      'ं।',
    'डिस्क पर पर्याप्त खाली स्थान नहीं है।',
    'नेटवर्क स्थान उपलब्ध नहीं है।',
    'इस कार्रवाई के लिए पर्याप्त मेमोरी नहीं ह' +
      'ै।',
    'फ़ाइल पढ़ी या लिखी नहीं जा सकी।',
    'विवरण: %s > %s.',
    'प्रोग्राम के फ़ोल्डर में कुछ सेटिंग फ़ाइ' +
      'लें नहीं बनाई जा सकीं: %s. डिफ़ॉल्ट मान उपयो' +
      'ग में हैं।',
    'सभी टैब और विंडो',
    'टैब या विंडो',
    'केवल चेतावनियाँ और त्रुटियाँ',
    '%s इस सत्र में किए गए काम को टैब या विंडो के अ' +
      'नुसार और हर त्रुटि का विवरण दिखाता है। फ़ा' +
      'इलों की सामग्री कभी दर्ज नहीं की जाती।',
    'जब कोई कार्य चल रहा हो, तब दूसरे कमांड प्रत' +
      'ीक्षा करते हैं। विंडो को खिसकाया और छोटा क' +
      'िया जा सकता है, और रद्द करें या Esc कार्य को र' +
      'ोक देता है।',
    'यदि कोई सेटिंग फ़ाइल नहीं है, तो वह डिफ़ॉल' +
      '्ट मानों के साथ फिर से बनाई जाती है।',
    'FastFile पहले से चल रहा है।',
    'यह पंक्ति यहाँ संपादित करने के लिए बहुत लंबी है।',
    'इस फ़ाइल में खोज केवल बड़े-छोटे अक्षरों का मिलान चालू होने पर काम करती है। इसे चालू करें और फिर से प्रयास करें।',
    'परीक्षण']);
  Put(alRussian, [
    'Не удалось завершить операцию.',
    'Файл или папка не найдены.',
    'Доступ запрещён. Проверьте разрешения файла или папки.',
    'Файл используется другой программой. Закройте его там и пов' +
      'торите попытку.',
    'На диске недостаточно свободного места.',
    'Сетевое расположение недоступно.',
    'Недостаточно памяти для этой операции.',
    'Не удалось прочитать или записать файл.',
    'Подробности: %s > %s.',
    'Некоторые файлы настроек не удалось создать в папке програм' +
      'мы: %s. Используются значения по умолчанию.',
    'Все вкладки и окна',
    'Вкладка или окно',
    'Только предупреждения и ошибки',
    '%s показывает, что было сделано в этом сеансе, по вкладкам или' +
      ' окнам, и подробности каждой ошибки. Содержимое файлов никог' +
      'да не записывается.',
    'Пока выполняется задача, остальные команды ждут. Окно можно ' +
      'перемещать и сворачивать, а кнопка отмены или Esc останавлива' +
      'ет задачу.',
    'Если файл настроек отсутствует, он создаётся заново со знач' +
      'ениями по умолчанию.',
    'FastFile уже запущен.',
    'Эта строка слишком длинная для редактирования здесь.',
    'В этом файле поиск работает только с учётом регистра. Включите этот параметр и повторите попытку.',
    'проверка']);
  Put(alKorean, [
    '작업을 완료할 수 없습니다.',
    '파일 또는 폴더를 찾을 수 없습니다.',
    '액세스가 거부되었습니다. 파일 또는 폴더의 권한을 확인하세요.',
    '다른 프로그램에서 파일을 사용 중입니다. 그 프로그램에서 닫은 후 다시 시도하세' +
      '요.',
    '디스크에 여유 공간이 부족합니다.',
    '네트워크 위치를 사용할 수 없습니다.',
    '이 작업에 필요한 메모리가 부족합니다.',
    '파일을 읽거나 쓸 수 없습니다.',
    '자세한 내용: %s > %s.',
    '프로그램 폴더에 일부 설정 파일을 만들 수 없습니다: %s. 기본값을 사용 중입니다.',
    '모든 탭과 창',
    '탭 또는 창',
    '경고와 오류만',
    '%s: 이 세션에서 수행한 작업을 탭이나 창별로 보여 주고 각 오류의 자세한 내용을 ' +
      '표시합니다. 파일 내용은 절대 기록되지 않습니다.',
    '작업이 실행되는 동안 다른 명령은 대기합니다. 창은 이동하거나 최소화할 수 있으' +
      '며, 취소 또는 Esc로 작업을 중지합니다.',
    '설정 파일이 없으면 기본값으로 다시 만들어집니다.',
    'FastFile이(가) 이미 실행 중입니다.',
    '이 줄은 너무 길어서 여기에서 편집할 수 없습니다.',
    '이 파일에서는 대소문자 구분을 켠 경우에만 검색할 수 있습니다. 이 옵션을 켜고 다시 시도하세요.',
    '테스트']);
  Put(alDutch, [
    'De bewerking kon niet worden voltooid.',
    'Het bestand of de map is niet gevonden.',
    'Toegang geweigerd. Controleer de machtigingen van het bestand of de map.',
    'Het bestand wordt door een ander programma gebruikt. Sluit het daar en probeer het opnieuw.',
    'Er is onvoldoende vrije ruimte op de schijf.',
    'De netwerklocatie is niet beschikbaar.',
    'Er is onvoldoende geheugen voor deze bewerking.',
    'Het bestand kon niet worden gelezen of geschreven.',
    'Details: %s > %s.',
    'Sommige instellingenbestanden konden niet in de programmamap worden gemaakt: %s. De standaardwaarden worden ge' +
      'bruikt.',
    'Alle tabbladen en vensters',
    'Tabblad of venster',
    'Alleen waarschuwingen en fouten',
    '%s toont wat er in deze sessie is gedaan, per tabblad of venster, en de details van elke fout. De inhoud van d' +
      'e bestanden wordt nooit vastgelegd.',
    'Terwijl een taak loopt, wachten de andere opdrachten. Het venster kan nog worden verplaatst en geminimaliseerd' +
      ', en Annuleren of Esc stopt de taak.',
    'Als een instellingenbestand ontbreekt, wordt het opnieuw gemaakt met de standaardwaarden.',
    'FastFile is al actief.',
    'Deze regel is te lang om hier te bewerken.',
    'In dit bestand werkt zoeken alleen als hoofdlettergevoelig zoeken is ingeschakeld. Schakel dit in en probeer het opnieuw.',
    'toets']);
  Put(alTurkish, [
    'İşlem tamamlanamadı.',
    'Dosya veya klasör bulunamadı.',
    'Erişim reddedildi. Dosya veya klasör izinlerini denetleyin.',
    'Dosya başka bir program tarafından kullanılıyor. Orada kapatıp yeniden deneyin.',
    'Diskte yeterli boş alan yok.',
    'Ağ konumu kullanılamıyor.',
    'Bu işlem için yeterli bellek yok.',
    'Dosya okunamadı veya yazılamadı.',
    'Ayrıntılar: %s > %s.',
    'Bazı ayar dosyaları program klasöründe oluşturulamadı: %s. Varsayılan değerler kullanılıyor.',
    'Tüm sekmeler ve pencereler',
    'Sekme veya pencere',
    'Yalnızca uyarılar ve hatalar',
    '%s, bu oturumda yapılanları sekme veya pencereye göre ve her hatanın ayrıntılarını gösterir. Dosyalar' +
      'ın içeriği asla kaydedilmez.',
    'Bir görev çalışırken diğer komutlar bekler. Pencere yine de taşınabilir ve simge durumuna küçültül' +
      'ebilir; İptal veya Esc görevi durdurur.',
    'Bir ayar dosyası eksikse varsayılan değerlerle yeniden oluşturulur.',
    'FastFile zaten çalışıyor.',
    'Bu satır burada düzenlenemeyecek kadar uzun.',
    'Bu dosyada arama yalnızca büyük/küçük harf eşleştirme açıkken çalışır. Bu seçeneği açıp yeniden deneyin.',
    'sınama']);
  Put(alUkrainian, [
    'Не вдалося завершити операцію.',
    'Файл або папку не знайдено.',
    'Доступ заборонено. Перевірте дозволи файлу або папки.',
    'Файл використовує інша програма. Закрийте його там і повтор' +
      'іть спробу.',
    'На диску недостатньо вільного місця.',
    'Мережеве розташування недоступне.',
    'Недостатньо пам''яті для цієї операції.',
    'Не вдалося прочитати або записати файл.',
    'Подробиці: %s > %s.',
    'Деякі файли налаштувань не вдалося створити в папці програм' +
      'и: %s. Використовуються типові значення.',
    'Усі вкладки та вікна',
    'Вкладка або вікно',
    'Лише попередження та помилки',
    '%s показує, що було зроблено в цьому сеансі, за вкладками або ' +
      'вікнами, і подробиці кожної помилки. Вміст файлів ніколи не ' +
      'записується.',
    'Поки виконується завдання, інші команди чекають. Вікно можн' +
      'а переміщувати та згортати, а кнопка скасування або Esc зупин' +
      'яє завдання.',
    'Якщо файл налаштувань відсутній, його буде створено знову з ' +
      'типовими значеннями.',
    'FastFile вже запущено.',
    'Цей рядок задовгий для редагування тут.',
    'У цьому файлі пошук працює лише з урахуванням регістру. Увімкніть цей параметр і повторіть спробу.',
    'перевірка']);
  Put(alThai, [
    'ไม่สามารถดำเนินการให้เสร็จสมบูรณ์ได้',
    'ไม่พบไฟล์หรือโฟลเดอร์',
    'การเข้าถึงถูกปฏิเสธ โปรดตรวจสอบสิทธิ์' +
      'ของไฟล์หรือโฟลเดอร์',
    'ไฟล์กำลังถูกใช้โดยโปรแกรมอื่น โปรดปิด' +
      'ไฟล์ในโปรแกรมนั้นแล้วลองอีกครั้ง',
    'พื้นที่ว่างบนดิสก์ไม่เพียงพอ',
    'ตำแหน่งเครือข่ายไม่พร้อมใช้งาน',
    'หน่วยความจำไม่เพียงพอสำหรับการดำเนิน' +
      'การนี้',
    'ไม่สามารถอ่านหรือเขียนไฟล์ได้',
    'รายละเอียด: %s > %s',
    'ไม่สามารถสร้างไฟล์การตั้งค่าบางไฟล์ใ' +
      'นโฟลเดอร์ของโปรแกรมได้: %s กำลังใช้ค่าเร' +
      'ิ่มต้น',
    'ทุกแท็บและทุกหน้าต่าง',
    'แท็บหรือหน้าต่าง',
    'เฉพาะคำเตือนและข้อผิดพลาด',
    '%s แสดงสิ่งที่ทำในเซสชันนี้ตามแท็บหรือ' +
      'หน้าต่าง และรายละเอียดของข้อผิดพลาดแต' +
      '่ละรายการ โดยไม่บันทึกเนื้อหาของไฟล์',
    'ขณะที่งานกำลังทำงาน คำสั่งอื่นจะรอ ยัง' +
      'สามารถย้ายและย่อหน้าต่างได้ และปุ่มยก' +
      'เลิกหรือ Esc จะหยุดงาน',
    'หากไม่มีไฟล์การตั้งค่า โปรแกรมจะสร้าง' +
      'ขึ้นใหม่ด้วยค่าเริ่มต้น',
    'FastFile กำลังทำงานอยู่แล้ว',
    'บรรทัดนี้ยาวเกินกว่าจะแก้ไขที่นี่ได้',
    'ในไฟล์นี้ การค้นหาจะทำงานเฉพาะเมื่อเปิดตัวเลือกแยกตัวพิมพ์ใหญ่-เล็ก โปรดเปิดตัวเลือกนี้แล้วลองอีกครั้ง',
    'ทดสอบ']);
  Put(alGreek, [
    'Δεν ήταν δυνατή η ολοκλήρωση της ενέργειας.',
    'Το αρχείο ή ο φάκελος δεν βρέθηκε.',
    'Δεν επιτρέπεται η πρόσβαση. Ελέγξτε τα δικαιώματα του αρχεί' +
      'ου ή του φακέλου.',
    'Το αρχείο χρησιμοποιείται από άλλο πρόγραμμα. Κλείστε το εκ' +
      'εί και δοκιμάστε ξανά.',
    'Δεν υπάρχει αρκετός ελεύθερος χώρος στον δίσκο.',
    'Η θέση δικτύου δεν είναι διαθέσιμη.',
    'Δεν υπάρχει αρκετή μνήμη για αυτήν την ενέργεια.',
    'Δεν ήταν δυνατή η ανάγνωση ή η εγγραφή του αρχείου.',
    'Λεπτομέρειες: %s > %s.',
    'Δεν ήταν δυνατή η δημιουργία ορισμένων αρχείων ρυθμίσεων στ' +
      'ον φάκελο του προγράμματος: %s. Χρησιμοποιούνται οι προεπιλε' +
      'γμένες τιμές.',
    'Όλες οι καρτέλες και τα παράθυρα',
    'Καρτέλα ή παράθυρο',
    'Μόνο προειδοποιήσεις και σφάλματα',
    '%s: δείχνει τι έγινε σε αυτήν τη συνεδρία, ανά καρτέλα ή παράθ' +
      'υρο, και τις λεπτομέρειες κάθε σφάλματος. Το περιεχόμενο των' +
      ' αρχείων δεν καταγράφεται ποτέ.',
    'Όσο εκτελείται μια εργασία, οι άλλες εντολές περιμένουν. Το ' +
      'παράθυρο μπορεί να μετακινηθεί και να ελαχιστοποιηθεί, και ' +
      'η Ακύρωση ή το Esc διακόπτει την εργασία.',
    'Αν λείπει ένα αρχείο ρυθμίσεων, δημιουργείται ξανά με τις πρ' +
      'οεπιλεγμένες τιμές.',
    'Το FastFile εκτελείται ήδη.',
    'Αυτή η γραμμή είναι πολύ μεγάλη για επεξεργασία εδώ.',
    'Σε αυτό το αρχείο η αναζήτηση λειτουργεί μόνο με διάκριση πεζών-κεφαλαίων. Ενεργοποιήστε αυτή την επιλογή και δοκιμάστε ξανά.',
    'δοκιμή']);
  Put(alNorwegian, [
    'Operasjonen kunne ikke fullføres.',
    'Filen eller mappen ble ikke funnet.',
    'Ingen tilgang. Kontroller tillatelsene for filen eller mappen.',
    'Filen er i bruk av et annet program. Lukk den der og prøv igjen.',
    'Det er ikke nok ledig plass på disken.',
    'Nettverksplasseringen er ikke tilgjengelig.',
    'Det er ikke nok minne til denne operasjonen.',
    'Filen kunne ikke leses eller skrives.',
    'Detaljer: %s > %s.',
    'Noen innstillingsfiler kunne ikke opprettes i programmappen: %s. Standardverdiene brukes.',
    'Alle faner og vinduer',
    'Fane eller vindu',
    'Bare advarsler og feil',
    '%s viser hva som er gjort i denne økten, per fane eller vindu, og detaljene for hver feil. Innholdet i filene' +
      ' blir aldri registrert.',
    'Mens en oppgave kjører, venter de andre kommandoene. Vinduet kan fortsatt flyttes og minimeres, og Avbryt ell' +
      'er Esc stopper oppgaven.',
    'Hvis en innstillingsfil mangler, opprettes den på nytt med standardverdiene.',
    'FastFile kjører allerede.',
    'Denne linjen er for lang til å redigeres her.',
    'I denne filen fungerer søk bare når det skilles mellom store og små bokstaver. Slå på dette valget og prøv igjen.',
    'prøve']);
  Put(alSwedish, [
    'Åtgärden kunde inte slutföras.',
    'Filen eller mappen hittades inte.',
    'Åtkomst nekad. Kontrollera behörigheterna för filen eller mappen.',
    'Filen används av ett annat program. Stäng den där och försök igen.',
    'Det finns inte tillräckligt med ledigt utrymme på disken.',
    'Nätverksplatsen är inte tillgänglig.',
    'Det finns inte tillräckligt med minne för åtgärden.',
    'Filen kunde inte läsas eller skrivas.',
    'Information: %s > %s.',
    'Vissa inställningsfiler kunde inte skapas i programmappen: %s. Standardvärdena används.',
    'Alla flikar och fönster',
    'Flik eller fönster',
    'Endast varningar och fel',
    '%s visar vad som har gjorts under sessionen, per flik eller fönster, och information om varje fel. Filernas i' +
      'nnehåll registreras aldrig.',
    'Medan en uppgift körs väntar de andra kommandona. Fönstret kan fortfarande flyttas och minimeras, och Avbry' +
      't eller Esc stoppar uppgiften.',
    'Om en inställningsfil saknas skapas den på nytt med standardvärdena.',
    'FastFile körs redan.',
    'Raden är för lång för att redigeras här.',
    'I den här filen fungerar sökning bara med skiftlägeskänslighet. Aktivera alternativet och försök igen.',
    'prov']);
  Put(alDanish, [
    'Handlingen kunne ikke fuldføres.',
    'Filen eller mappen blev ikke fundet.',
    'Adgang nægtet. Kontrollér tilladelserne til filen eller mappen.',
    'Filen bruges af et andet program. Luk den der, og prøv igen.',
    'Der er ikke nok ledig plads på disken.',
    'Netværksplaceringen er ikke tilgængelig.',
    'Der er ikke nok hukommelse til denne handling.',
    'Filen kunne ikke læses eller skrives.',
    'Detaljer: %s > %s.',
    'Nogle indstillingsfiler kunne ikke oprettes i programmappen: %s. Standardværdierne bruges.',
    'Alle faner og vinduer',
    'Fane eller vindue',
    'Kun advarsler og fejl',
    '%s viser, hvad der er gjort i denne session, pr. fane eller vindue, og detaljerne for hver fejl. Filernes indh' +
      'old registreres aldrig.',
    'Mens en opgave kører, venter de andre kommandoer. Vinduet kan stadig flyttes og minimeres, og Annuller eller ' +
      'Esc stopper opgaven.',
    'Hvis en indstillingsfil mangler, oprettes den igen med standardværdierne.',
    'FastFile kører allerede.',
    'Denne linje er for lang til at blive redigeret her.',
    'I denne fil virker søgning kun, når der skelnes mellem store og små bogstaver. Slå indstillingen til, og prøv igen.',
    'prøve']);
  Put(alIcelandic, [
    'Ekki tókst að ljúka aðgerðinni.',
    'Skráin eða mappan fannst ekki.',
    'Aðgangi hafnað. Athugaðu heimildir skrárinnar eða möppunnar.',
    'Annað forrit er að nota skrána. Lokaðu henni þar og reyndu aftur.',
    'Ekki er nóg laust pláss á diskinum.',
    'Netstaðsetningin er ekki tiltæk.',
    'Ekki er nóg minni fyrir þessa aðgerð.',
    'Ekki tókst að lesa eða skrifa skrána.',
    'Nánar: %s > %s.',
    'Ekki tókst að búa til sumar stillingaskrár í möppu forritsins: %s. Sjálfgefin gildi eru notuð.',
    'Allir flipar og gluggar',
    'Flipi eða gluggi',
    'Aðeins viðvaranir og villur',
    '%s sýnir hvað var gert í þessari lotu, eftir flipa eða glugga, og nánari upplýsingar um hverja villu. I' +
      'nnihald skránna er aldrei skráð.',
    'Á meðan verk er í gangi bíða aðrar skipanir. Áfram er hægt að færa og lágmarka gluggann og Hætta v' +
      'ið eða Esc stöðvar verkið.',
    'Ef stillingaskrá vantar er hún búin til aftur með sjálfgefnum gildum.',
    'FastFile er þegar í gangi.',
    'Þessi lína er of löng til að breyta henni hér.',
    'Í þessari skrá virkar leit aðeins þegar greint er á milli há- og lágstafa. Kveiktu á þeim valkosti og reyndu aftur.',
    'prófun']);
  Put(alFinnish, [
    'Toimintoa ei voitu suorittaa loppuun.',
    'Tiedostoa tai kansiota ei löytynyt.',
    'Käyttö estetty. Tarkista tiedoston tai kansion käyttöoikeudet.',
    'Tiedosto on toisen ohjelman käytössä. Sulje se siellä ja yritä uudelleen.',
    'Levyllä ei ole tarpeeksi vapaata tilaa.',
    'Verkkosijainti ei ole käytettävissä.',
    'Muisti ei riitä tähän toimintoon.',
    'Tiedostoa ei voitu lukea tai kirjoittaa.',
    'Tiedot: %s > %s.',
    'Joitakin asetustiedostoja ei voitu luoda ohjelman kansioon: %s. Käytössä ovat oletusarvot.',
    'Kaikki välilehdet ja ikkunat',
    'Välilehti tai ikkuna',
    'Vain varoitukset ja virheet',
    '%s näyttää, mitä tässä istunnossa on tehty, välilehden tai ikkunan mukaan, sekä kunkin virheen tiedot.' +
      ' Tiedostojen sisältöä ei koskaan kirjata.',
    'Kun tehtävä on käynnissä, muut komennot odottavat. Ikkunaa voi silti siirtää ja pienentää, ja Peruuta ' +
      'tai Esc pysäyttää tehtävän.',
    'Jos asetustiedosto puuttuu, se luodaan uudelleen oletusarvoilla.',
    'FastFile on jo käynnissä.',
    'Tämä rivi on liian pitkä muokattavaksi tässä.',
    'Tässä tiedostossa haku toimii vain, kun isot ja pienet kirjaimet erotellaan. Ota asetus käyttöön ja yritä uudelleen.',
    'testi']);
  Put(alVietnamese, [
    'Không thể hoàn tất thao tác.',
    'Không tìm thấy tệp hoặc thư mục.',
    'Truy cập bị từ chối. Hãy kiểm tra quyền của tệp hoặc thư mục.',
    'Tệp đang được chương trình khác sử dụng. Hãy đóng tệp ở đó rồi thử lại.',
    'Ổ đĩa không đủ dung lượng trống.',
    'Vị trí mạng không khả dụng.',
    'Không đủ bộ nhớ cho thao tác này.',
    'Không thể đọc hoặc ghi tệp.',
    'Chi tiết: %s > %s.',
    'Không thể tạo một số tệp cài đặt trong thư mục chương trình: %s. Đang dùng các giá tr' +
      'ị mặc định.',
    'Tất cả các thẻ và cửa sổ',
    'Thẻ hoặc cửa sổ',
    'Chỉ cảnh báo và lỗi',
    '%s cho biết những gì đã làm trong phiên này, theo thẻ hoặc cửa sổ, và chi tiết của từ' +
      'ng lỗi. Nội dung tệp không bao giờ được ghi lại.',
    'Khi một tác vụ đang chạy, các lệnh khác sẽ chờ. Vẫn có thể di chuyển và thu nhỏ cử' +
      'a sổ, và Hủy hoặc Esc sẽ dừng tác vụ.',
    'Nếu thiếu tệp cài đặt, tệp sẽ được tạo lại với các giá trị mặc định.',
    'FastFile đang chạy.',
    'Dòng này quá dài để chỉnh sửa tại đây.',
    'Trong tệp này, tính năng tìm kiếm chỉ hoạt động khi bật phân biệt chữ hoa chữ thường. Hãy bật tùy chọn này rồi thử lại.',
    'kiểm tra']);
end;

end.
