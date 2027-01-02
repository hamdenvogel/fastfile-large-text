unit uI18nCloud;

{ Textos das pastas sincronizadas da nuvem e dos arquivos "somente online", nos 30 idiomas. }

interface

uses
  uI18nFileFormat;

procedure AddCloudTexts(const APut: TFFmtPut);

implementation

uses
  uI18n;

const
  cKeys: array[0..11] of string = (
    'Cloud.Menu',
    'Cloud.None',
    'Cloud.Title',
    'Cloud.AskOnline: %s',
    'Cloud.AskMaybe: %s',
    'Cloud.AskMany: %s %s',
    'Cloud.Always',
    'Cloud.Loading',
    'Prefs.AskCloudDownload',
    'Err.Cloud',
    'Cloud.Help',
    'Tip.CloudFolders');

procedure AddCloudTexts(const APut: TFFmtPut);

  procedure Put(ALang: TAppLanguage; const ATexts: array of string);
  var
    I: Integer;
  begin
    for I := 0 to High(cKeys) do APut(ALang, cKeys[I], ATexts[I]);
  end;

begin
  Put(alEnglish, [
    'Synced cloud folders',
    'No OneDrive, Dropbox or Google Drive folder was found on this computer.',
    'Cloud file',
    'The content is only in the cloud, not on this computer:'#13#10 +
      '%s'#13#10#13#10 +
      'It has to be downloaded in full to be opened. Download it now?',
    'Google Drive does not tell whether the content is already on this computer:'#13#10 +
      '%s'#13#10#13#10 +
      'It may have to be downloaded in full. Continue?',
    'The chosen folders have %s files (%s) whose content is, or may be, only in the cloud.'#13#10#13#10 +
      'Yes: download them and include them.'#13#10 +
      'No: continue without them.'#13#10 +
      'Cancel: do not start.',
    'Always download without asking',
    'Downloading from the cloud...',
    'Ask before downloading large files that are only in the cloud',
    'The file could not be downloaded from the cloud. Check the Internet connection and that the sync ' +
      'program is running, and try again.',
    'The File menu and the Recent Files tab open the OneDrive, Dropbox and Google Drive folders of this ' +
      'computer. Before reading a file that is only in the cloud, FastFile tells its size and downloads it ' +
      'with progress and Cancel.',
    'Opens a file from the OneDrive, Dropbox or Google Drive folders of this computer.']);
  Put(alPortuguese, [
    'Pastas sincronizadas da nuvem',
    'Nenhuma pasta do OneDrive, do Dropbox ou do Google Drive foi encontrada neste computador.',
    'Arquivo na nuvem',
    'O conteúdo está só na nuvem, não neste computador:'#13#10 +
      '%s'#13#10#13#10 +
      'Ele precisa ser baixado inteiro para ser aberto. Baixar agora?',
    'O Google Drive não informa se o conteúdo já está neste computador:'#13#10 +
      '%s'#13#10#13#10 +
      'Talvez ele precise ser baixado inteiro. Continuar?',
    'As pastas escolhidas têm %s arquivos (%s) cujo conteúdo está, ou pode estar, só na nuvem.'#13#10#13#10 +
      'Sim: baixar e incluir esses arquivos.'#13#10 +
      'Não: continuar sem eles.'#13#10 +
      'Cancelar: não começar.',
    'Sempre baixar sem perguntar',
    'Baixando da nuvem...',
    'Perguntar antes de baixar arquivos grandes que estão só na nuvem',
    'Não foi possível baixar o arquivo da nuvem. Confira a conexão com a Internet e se o programa de ' +
      'sincronização está aberto, e tente de novo.',
    'O menu Arquivo e a aba Arquivos recentes abrem as pastas do OneDrive, do Dropbox e do Google Drive ' +
      'deste computador. Antes de ler um arquivo que está só na nuvem, o FastFile informa o tamanho e o ' +
      'baixa com progresso e Cancelar.',
    'Abre um arquivo das pastas do OneDrive, do Dropbox ou do Google Drive deste computador.']);
  Put(alSpanish, [
    'Carpetas sincronizadas de la nube',
    'No se encontró ninguna carpeta de OneDrive, Dropbox o Google Drive en este equipo.',
    'Archivo en la nube',
    'El contenido está solo en la nube, no en este equipo:'#13#10 +
      '%s'#13#10#13#10 +
      'Hay que descargarlo completo para abrirlo. ¿Descargarlo ahora?',
    'Google Drive no indica si el contenido ya está en este equipo:'#13#10 +
      '%s'#13#10#13#10 +
      'Puede que haya que descargarlo completo. ¿Continuar?',
    'Las carpetas elegidas tienen %s archivos (%s) cuyo contenido está, o puede estar, solo en la nube.'#13#10#13#10 +
      'Sí: descargarlos e incluirlos.'#13#10 +
      'No: continuar sin ellos.'#13#10 +
      'Cancelar: no empezar.',
    'Descargar siempre sin preguntar',
    'Descargando de la nube...',
    'Preguntar antes de descargar archivos grandes que están solo en la nube',
    'No se pudo descargar el archivo de la nube. Compruebe la conexión a Internet y que el programa de ' +
      'sincronización esté abierto, e inténtelo de nuevo.',
    'El menú Archivo y la pestaña Archivos recientes abren las carpetas de OneDrive, Dropbox y Google ' +
      'Drive de este equipo. Antes de leer un archivo que está solo en la nube, FastFile indica su tamaño ' +
      'y lo descarga con progreso y Cancelar.',
    'Abre un archivo de las carpetas de OneDrive, Dropbox o Google Drive de este equipo.']);
  Put(alFrench, [
    'Dossiers cloud synchronisés',
    'Aucun dossier OneDrive, Dropbox ou Google Drive n''a été trouvé sur cet ordinateur.',
    'Fichier dans le cloud',
    'Le contenu est uniquement dans le cloud, pas sur cet ordinateur :'#13#10 +
      '%s'#13#10#13#10 +
      'Il doit être téléchargé en entier pour être ouvert. Le télécharger maintenant ?',
    'Google Drive n''indique pas si le contenu est déjà sur cet ordinateur :'#13#10 +
      '%s'#13#10#13#10 +
      'Il faudra peut-être le télécharger en entier. Continuer ?',
    'Les dossiers choisis contiennent %s fichiers (%s) dont le contenu est, ou peut être, uniquement ' +
      'dans le cloud.'#13#10#13#10 +
      'Oui : les télécharger et les inclure.'#13#10 +
      'Non : continuer sans eux.'#13#10 +
      'Annuler : ne pas commencer.',
    'Toujours télécharger sans demander',
    'Téléchargement depuis le cloud...',
    'Demander avant de télécharger les gros fichiers présents uniquement dans le cloud',
    'Le fichier n''a pas pu être téléchargé depuis le cloud. Vérifiez la connexion Internet et que le ' +
      'programme de synchronisation est ouvert, puis réessayez.',
    'Le menu Fichier et l''onglet Fichiers récents ouvrent les dossiers OneDrive, Dropbox et Google Drive ' +
      'de cet ordinateur. Avant de lire un fichier présent uniquement dans le cloud, FastFile indique sa ' +
      'taille et le télécharge avec progression et Annuler.',
    'Ouvre un fichier des dossiers OneDrive, Dropbox ou Google Drive de cet ordinateur.']);
  Put(alGerman, [
    'Synchronisierte Cloud-Ordner',
    'Auf diesem Computer wurde kein Ordner von OneDrive, Dropbox oder Google Drive gefunden.',
    'Datei in der Cloud',
    'Der Inhalt liegt nur in der Cloud, nicht auf diesem Computer:'#13#10 +
      '%s'#13#10#13#10 +
      'Zum Öffnen muss er vollständig heruntergeladen werden. Jetzt herunterladen?',
    'Google Drive gibt nicht an, ob der Inhalt bereits auf diesem Computer liegt:'#13#10 +
      '%s'#13#10#13#10 +
      'Eventuell muss er vollständig heruntergeladen werden. Fortfahren?',
    'Die gewählten Ordner enthalten %s Dateien (%s), deren Inhalt nur in der Cloud liegt oder liegen ' +
      'könnte.'#13#10#13#10 +
      'Ja: herunterladen und einbeziehen.'#13#10 +
      'Nein: ohne sie fortfahren.'#13#10 +
      'Abbrechen: nicht starten.',
    'Immer ohne Nachfrage herunterladen',
    'Wird aus der Cloud heruntergeladen...',
    'Vor dem Herunterladen großer Dateien fragen, die nur in der Cloud liegen',
    'Die Datei konnte nicht aus der Cloud heruntergeladen werden. Prüfen Sie die Internetverbindung und ' +
      'ob das Synchronisierungsprogramm läuft, und versuchen Sie es erneut.',
    'Das Menü Datei und die Registerkarte mit den zuletzt verwendeten Dateien öffnen die Ordner von ' +
      'OneDrive, Dropbox und Google Drive auf diesem Computer. Bevor eine Datei gelesen wird, die nur in ' +
      'der Cloud liegt, nennt FastFile ihre Größe und lädt sie mit Fortschritt und Abbrechen herunter.',
    'Öffnet eine Datei aus den Ordnern von OneDrive, Dropbox oder Google Drive auf diesem Computer.']);
  Put(alItalian, [
    'Cartelle cloud sincronizzate',
    'Nessuna cartella di OneDrive, Dropbox o Google Drive trovata su questo computer.',
    'File nel cloud',
    'Il contenuto è solo nel cloud, non su questo computer:'#13#10 +
      '%s'#13#10#13#10 +
      'Per aprirlo deve essere scaricato per intero. Scaricarlo ora?',
    'Google Drive non indica se il contenuto è già su questo computer:'#13#10 +
      '%s'#13#10#13#10 +
      'Potrebbe essere necessario scaricarlo per intero. Continuare?',
    'Le cartelle scelte contengono %s file (%s) il cui contenuto è, o potrebbe essere, solo nel cloud.'#13#10#13#10 +
      'Sì: scaricarli e includerli.'#13#10 +
      'No: continuare senza di essi.'#13#10 +
      'Annulla: non iniziare.',
    'Scarica sempre senza chiedere',
    'Download dal cloud...',
    'Chiedi prima di scaricare file grandi presenti solo nel cloud',
    'Impossibile scaricare il file dal cloud. Controllare la connessione a Internet e che il programma ' +
      'di sincronizzazione sia aperto, quindi riprovare.',
    'Il menu File e la scheda dei file recenti aprono le cartelle di OneDrive, Dropbox e Google Drive di ' +
      'questo computer. Prima di leggere un file presente solo nel cloud, FastFile ne indica la dimensione ' +
      'e lo scarica con avanzamento e Annulla.',
    'Apre un file dalle cartelle di OneDrive, Dropbox o Google Drive di questo computer.']);
  Put(alPolish, [
    'Zsynchronizowane foldery chmury',
    'Na tym komputerze nie znaleziono folderu OneDrive, Dropbox ani Google Drive.',
    'Plik w chmurze',
    'Zawartość jest tylko w chmurze, a nie na tym komputerze:'#13#10 +
      '%s'#13#10#13#10 +
      'Aby ją otworzyć, trzeba pobrać całość. Pobrać teraz?',
    'Google Drive nie podaje, czy zawartość jest już na tym komputerze:'#13#10 +
      '%s'#13#10#13#10 +
      'Może być konieczne pobranie całości. Kontynuować?',
    'Wybrane foldery zawierają pliki (liczba: %s, %s), których zawartość jest lub może być tylko w ' +
      'chmurze.'#13#10#13#10 +
      'Tak: pobierz je i uwzględnij.'#13#10 +
      'Nie: kontynuuj bez nich.'#13#10 +
      'Anuluj: nie rozpoczynaj.',
    'Zawsze pobieraj bez pytania',
    'Pobieranie z chmury...',
    'Pytaj przed pobraniem dużych plików, które są tylko w chmurze',
    'Nie udało się pobrać pliku z chmury. Sprawdź połączenie z Internetem i czy program do ' +
      'synchronizacji jest uruchomiony, a następnie spróbuj ponownie.',
    'Menu Plik i karta ostatnich plików otwierają foldery OneDrive, Dropbox i Google Drive na tym ' +
      'komputerze. Przed odczytem pliku, który jest tylko w chmurze, FastFile podaje jego rozmiar i ' +
      'pobiera go, pokazując postęp i przycisk Anuluj.',
    'Otwiera plik z folderów OneDrive, Dropbox lub Google Drive na tym komputerze.']);
  Put(alPortuguesePT, [
    'Pastas sincronizadas da nuvem',
    'Não foi encontrada nenhuma pasta do OneDrive, do Dropbox ou do Google Drive neste computador.',
    'Ficheiro na nuvem',
    'O conteúdo está apenas na nuvem, não neste computador:'#13#10 +
      '%s'#13#10#13#10 +
      'Tem de ser transferido na totalidade para ser aberto. Transferir agora?',
    'O Google Drive não indica se o conteúdo já está neste computador:'#13#10 +
      '%s'#13#10#13#10 +
      'Pode ser necessário transferi-lo na totalidade. Continuar?',
    'As pastas escolhidas têm %s ficheiros (%s) cujo conteúdo está, ou pode estar, apenas na nuvem.'#13#10#13#10 +
      'Sim: transferir e incluir esses ficheiros.'#13#10 +
      'Não: continuar sem eles.'#13#10 +
      'Cancelar: não começar.',
    'Transferir sempre sem perguntar',
    'A transferir da nuvem...',
    'Perguntar antes de transferir ficheiros grandes que estão apenas na nuvem',
    'Não foi possível transferir o ficheiro da nuvem. Verifique a ligação à Internet e se o programa de ' +
      'sincronização está aberto, e tente novamente.',
    'O menu Ficheiro e o separador de ficheiros recentes abrem as pastas do OneDrive, do Dropbox e do ' +
      'Google Drive deste computador. Antes de ler um ficheiro que está apenas na nuvem, o FastFile indica ' +
      'o tamanho e transfere-o com progresso e Cancelar.',
    'Abre um ficheiro das pastas do OneDrive, do Dropbox ou do Google Drive deste computador.']);
  Put(alRomanian, [
    'Foldere cloud sincronizate',
    'Nu s-a găsit niciun folder OneDrive, Dropbox sau Google Drive pe acest computer.',
    'Fișier în cloud',
    'Conținutul se află doar în cloud, nu pe acest computer:'#13#10 +
      '%s'#13#10#13#10 +
      'Pentru a fi deschis, trebuie descărcat în întregime. Îl descărcați acum?',
    'Google Drive nu indică dacă conținutul este deja pe acest computer:'#13#10 +
      '%s'#13#10#13#10 +
      'Este posibil să trebuiască descărcat în întregime. Continuați?',
    'Folderele alese au %s fișiere (%s) al căror conținut este sau poate fi doar în cloud.'#13#10#13#10 +
      'Da: descărcați-le și includeți-le.'#13#10 +
      'Nu: continuați fără ele.'#13#10 +
      'Anulare: nu începeți.',
    'Descarcă întotdeauna fără a întreba',
    'Se descarcă din cloud...',
    'Întreabă înainte de a descărca fișiere mari aflate doar în cloud',
    'Fișierul nu a putut fi descărcat din cloud. Verificați conexiunea la Internet și dacă programul de ' +
      'sincronizare este pornit, apoi încercați din nou.',
    'Meniul Fișier și fila cu fișiere recente deschid folderele OneDrive, Dropbox și Google Drive de pe ' +
      'acest computer. Înainte de a citi un fișier aflat doar în cloud, FastFile îi indică dimensiunea și ' +
      'îl descarcă cu progres și Anulare.',
    'Deschide un fișier din folderele OneDrive, Dropbox sau Google Drive de pe acest computer.']);
  Put(alHungarian, [
    'Szinkronizált felhőmappák',
    'Ezen a számítógépen nem található OneDrive-, Dropbox- vagy Google Drive-mappa.',
    'Fájl a felhőben',
    'A tartalom csak a felhőben van, ezen a számítógépen nincs:'#13#10 +
      '%s'#13#10#13#10 +
      'A megnyitáshoz teljesen le kell tölteni. Letölti most?',
    'A Google Drive nem jelzi, hogy a tartalom már ezen a számítógépen van-e:'#13#10 +
      '%s'#13#10#13#10 +
      'Lehet, hogy teljesen le kell tölteni. Folytatja?',
    'A kiválasztott mappákban %s olyan fájl van (%s), amelynek tartalma csak a felhőben van vagy lehet.'#13#10#13#10 +
      'Igen: letöltés és feldolgozás.'#13#10 +
      'Nem: folytatás nélkülük.'#13#10 +
      'Mégse: nem indul el.',
    'Letöltés mindig kérdés nélkül',
    'Letöltés a felhőből...',
    'Kérdezzen, mielőtt letölti a csak a felhőben lévő nagy fájlokat',
    'A fájlt nem sikerült letölteni a felhőből. Ellenőrizze az internetkapcsolatot és hogy fut-e a ' +
      'szinkronizáló program, majd próbálja újra.',
    'A Fájl menü és a legutóbbi fájlok lapja megnyitja a számítógép OneDrive-, Dropbox- és Google ' +
      'Drive-mappáit. Mielőtt beolvasna egy csak a felhőben lévő fájlt, a FastFile közli a méretét, és ' +
      'letölti, a folyamat kijelzésével és Mégse gombbal.',
    'Fájl megnyitása a számítógép OneDrive-, Dropbox- vagy Google Drive-mappáiból.']);
  Put(alCzech, [
    'Synchronizované cloudové složky',
    'V tomto počítači nebyla nalezena žádná složka OneDrive, Dropbox ani Google Drive.',
    'Soubor v cloudu',
    'Obsah je pouze v cloudu, ne v tomto počítači:'#13#10 +
      '%s'#13#10#13#10 +
      'K otevření je nutné stáhnout jej celý. Stáhnout nyní?',
    'Google Drive neuvádí, zda je obsah již v tomto počítači:'#13#10 +
      '%s'#13#10#13#10 +
      'Možná bude nutné stáhnout jej celý. Pokračovat?',
    'Vybrané složky obsahují soubory (počet: %s, %s), jejichž obsah je nebo může být pouze v cloudu.'#13#10#13#10 +
      'Ano: stáhnout je a zahrnout.'#13#10 +
      'Ne: pokračovat bez nich.'#13#10 +
      'Zrušit: nezačínat.',
    'Vždy stáhnout bez dotazu',
    'Stahování z cloudu...',
    'Zeptat se před stažením velkých souborů, které jsou pouze v cloudu',
    'Soubor se nepodařilo stáhnout z cloudu. Zkontrolujte připojení k Internetu a zda je spuštěn ' +
      'synchronizační program, a zkuste to znovu.',
    'Nabídka Soubor a karta posledních souborů otevírají složky OneDrive, Dropbox a Google Drive v tomto ' +
      'počítači. Před čtením souboru, který je pouze v cloudu, FastFile uvede jeho velikost a stáhne jej s ' +
      'průběhem a tlačítkem Zrušit.',
    'Otevře soubor ze složek OneDrive, Dropbox nebo Google Drive v tomto počítači.']);
  Put(alJapanese, [
    '同期されたクラウドフォルダー',
    'このコンピューターに OneDrive、Dropbox、Google ドライブのフォルダーは見つかりませんでした。',
    'クラウド上のファイル',
    '内容はクラウドにのみあり、このコンピューターにはありません:'#13#10 +
      '%s'#13#10#13#10 +
      '開くには全体をダウンロードする必要があります。今すぐダウンロードしますか?',
    'Google ドライブでは、内容がこのコンピューターにあるかどうかを確認できません:'#13#10 +
      '%s'#13#10#13#10 +
      '全体のダウンロードが必要になる場合があります。続行しますか?',
    '選択したフォルダーには、内容がクラウドにのみある、またはその可能性があるファイルが %s 個 (%s) あります。'#13#10#13#10 +
      'はい: ダウンロードして対象に含めます。'#13#10 +
      'いいえ: 含めずに続行します。'#13#10 +
      'キャンセル: 開始しません。',
    '常に確認せずにダウンロードする',
    'クラウドからダウンロード中...',
    'クラウドにのみある大きなファイルをダウンロードする前に確認する',
    'クラウドからファイルをダウンロードできませんでした。インターネット接続と同期プログラムが起動していることを確認して、もう一度お試しください。',
    'ファイルメニューと最近使ったファイルのタブから、このコンピューターの OneDrive、Dropbox、Google ' +
      'ドライブのフォルダーを開けます。クラウドにのみあるファイルを読み込む前に、FastFile はサイズを表示し、進行状況とキャンセル付きでダウンロードします。',
    'このコンピューターの OneDrive、Dropbox、Google ドライブのフォルダーからファイルを開きます。']);
  Put(alChineseSimplified, [
    '已同步的云文件夹',
    '在此计算机上未找到 OneDrive、Dropbox 或 Google Drive 文件夹。',
    '云端文件',
    '内容仅在云端,不在此计算机上:'#13#10 +
      '%s'#13#10#13#10 +
      '需要完整下载后才能打开。现在下载吗?',
    'Google Drive 不提供内容是否已在此计算机上的信息:'#13#10 +
      '%s'#13#10#13#10 +
      '可能需要完整下载。是否继续?',
    '所选文件夹中有 %s 个文件(%s)的内容仅在或可能仅在云端。'#13#10#13#10 +
      '是:下载并包含这些文件。'#13#10 +
      '否:不包含它们并继续。'#13#10 +
      '取消:不开始。',
    '始终直接下载,不再询问',
    '正在从云端下载...',
    '下载仅在云端的大文件前先询问',
    '无法从云端下载文件。请检查 Internet 连接以及同步程序是否正在运行,然后重试。',
    '“文件”菜单和最近文件选项卡可打开此计算机上的 OneDrive、Dropbox 和 Google Drive 文件夹。在读取仅在云端的文件之前,FastFile ' +
      '会告知其大小,并在下载时显示进度和取消按钮。',
    '从此计算机的 OneDrive、Dropbox 或 Google Drive 文件夹打开文件。']);
  Put(alChineseTraditional, [
    '已同步的雲端資料夾',
    '在此電腦上找不到 OneDrive、Dropbox 或 Google Drive 資料夾。',
    '雲端檔案',
    '內容僅在雲端,不在此電腦上:'#13#10 +
      '%s'#13#10#13#10 +
      '需要完整下載後才能開啟。要立即下載嗎?',
    'Google Drive 不提供內容是否已在此電腦上的資訊:'#13#10 +
      '%s'#13#10#13#10 +
      '可能需要完整下載。要繼續嗎?',
    '所選資料夾中有 %s 個檔案(%s)的內容僅在或可能僅在雲端。'#13#10#13#10 +
      '是:下載並包含這些檔案。'#13#10 +
      '否:不包含它們並繼續。'#13#10 +
      '取消:不開始。',
    '一律直接下載,不再詢問',
    '正在從雲端下載...',
    '下載僅在雲端的大型檔案前先詢問',
    '無法從雲端下載檔案。請檢查網際網路連線以及同步程式是否正在執行,然後再試一次。',
    '「檔案」功能表和最近的檔案分頁可開啟此電腦上的 OneDrive、Dropbox 和 Google Drive 資料夾。在讀取僅在雲端的檔案之前,FastFile ' +
      '會告知其大小,並在下載時顯示進度和取消按鈕。',
    '從此電腦的 OneDrive、Dropbox 或 Google Drive 資料夾開啟檔案。']);
  Put(alArabic, [
    'مجلدات السحابة المتزامنة',
    'لم يتم العثور على أي مجلد OneDrive أو Dropbox أو Google Drive على هذا الكمبيوتر.',
    'ملف في السحابة',
    'المحتوى موجود في السحابة فقط، وليس على هذا الكمبيوتر:'#13#10 +
      '%s'#13#10#13#10 +
      'يجب تنزيله بالكامل لفتحه. هل تريد تنزيله الآن؟',
    'لا يوضح Google Drive ما إذا كان المحتوى موجودًا بالفعل على هذا الكمبيوتر:'#13#10 +
      '%s'#13#10#13#10 +
      'قد يلزم تنزيله بالكامل. هل تريد المتابعة؟',
    'تحتوي المجلدات المختارة على ملفات (العدد: %s، %s) يوجد محتواها، أو قد يوجد، في السحابة فقط.'#13#10#13#10 +
      'نعم: تنزيلها وتضمينها.'#13#10 +
      'لا: المتابعة بدونها.'#13#10 +
      'إلغاء: عدم البدء.',
    'التنزيل دائمًا دون سؤال',
    'جارٍ التنزيل من السحابة...',
    'السؤال قبل تنزيل الملفات الكبيرة الموجودة في السحابة فقط',
    'تعذر تنزيل الملف من السحابة. تحقق من الاتصال بالإنترنت ومن تشغيل برنامج المزامنة، ثم حاول مرة أخرى.',
    'تفتح قائمة ملف وعلامة تبويب الملفات الأخيرة مجلدات OneDrive وDropbox وGoogle Drive على هذا ' +
      'الكمبيوتر. قبل قراءة ملف موجود في السحابة فقط، يعرض FastFile حجمه وينزّله مع إظهار التقدم وزر ' +
      'الإلغاء.',
    'يفتح ملفًا من مجلدات OneDrive أو Dropbox أو Google Drive على هذا الكمبيوتر.']);
  Put(alHebrew, [
    'תיקיות ענן מסונכרנות',
    'לא נמצאה תיקייה של OneDrive, Dropbox או Google Drive במחשב זה.',
    'קובץ בענן',
    'התוכן נמצא רק בענן ולא במחשב זה:'#13#10 +
      '%s'#13#10#13#10 +
      'יש להוריד אותו במלואו כדי לפתוח אותו. להוריד עכשיו?',
    'Google Drive אינו מציין אם התוכן כבר נמצא במחשב זה:'#13#10 +
      '%s'#13#10#13#10 +
      'ייתכן שיהיה צורך להוריד אותו במלואו. להמשיך?',
    'בתיקיות שנבחרו יש %s קבצים (%s) שתוכנם נמצא, או עשוי להימצא, רק בענן.'#13#10#13#10 +
      'כן: להוריד ולכלול אותם.'#13#10 +
      'לא: להמשיך בלעדיהם.'#13#10 +
      'ביטול: לא להתחיל.',
    'להוריד תמיד בלי לשאול',
    'מוריד מהענן...',
    'לשאול לפני הורדת קבצים גדולים שנמצאים רק בענן',
    'לא ניתן היה להוריד את הקובץ מהענן. בדקו את החיבור לאינטרנט ושתוכנת הסנכרון פועלת, ונסו שוב.',
    'תפריט קובץ וכרטיסיית הקבצים האחרונים פותחים את התיקיות של OneDrive, Dropbox ו-Google Drive במחשב ' +
      'זה. לפני קריאת קובץ שנמצא רק בענן, FastFile מציין את גודלו ומוריד אותו עם התקדמות וביטול.',
    'פותח קובץ מהתיקיות של OneDrive, Dropbox או Google Drive במחשב זה.']);
  Put(alHindi, [
    'सिंक किए गए क्लाउड फ़ोल्डर',
    'इस कंप्यूटर पर OneDrive, Dropbox या Google Drive का कोई फ़ोल्डर नहीं मिला।',
    'क्लाउड में फ़ाइल',
    'सामग्री केवल क्लाउड में है, इस कंप्यूटर पर नहीं:'#13#10 +
      '%s'#13#10#13#10 +
      'इसे खोलने के लिए पूरा डाउनलोड करना होगा। अभी डाउनलोड करें?',
    'Google Drive यह नहीं बताता कि सामग्री इस कंप्यूटर पर पहले से है या नहीं:'#13#10 +
      '%s'#13#10#13#10 +
      'इसे पूरा डाउनलोड करना पड़ सकता है। जारी रखें?',
    'चुने गए फ़ोल्डरों में %s फ़ाइलें (%s) हैं जिनकी सामग्री केवल क्लाउड में है या हो सकती है।'#13#10#13#10 +
      'हाँ: इन्हें डाउनलोड करके शामिल करें।'#13#10 +
      'नहीं: इनके बिना जारी रखें।'#13#10 +
      'रद्द करें: शुरू न करें।',
    'हमेशा बिना पूछे डाउनलोड करें',
    'क्लाउड से डाउनलोड हो रहा है...',
    'केवल क्लाउड में मौजूद बड़ी फ़ाइलें डाउनलोड करने से पहले पूछें',
    'फ़ाइल क्लाउड से डाउनलोड नहीं हो सकी। इंटरनेट कनेक्शन जाँचें और देखें कि सिंक प्रोग्राम चल रहा है, ' +
      'फिर दोबारा कोशिश करें।',
    'फ़ाइल मेनू और हाल की फ़ाइलों का टैब इस कंप्यूटर के OneDrive, Dropbox और Google Drive फ़ोल्डर खोलते ' +
      'हैं। केवल क्लाउड में मौजूद फ़ाइल पढ़ने से पहले FastFile उसका आकार बताता है और उसे प्रगति तथा रद्द ' +
      'करें के साथ डाउनलोड करता है।',
    'इस कंप्यूटर के OneDrive, Dropbox या Google Drive फ़ोल्डरों से फ़ाइल खोलता है।']);
  Put(alRussian, [
    'Синхронизированные облачные папки',
    'На этом компьютере не найдены папки OneDrive, Dropbox или Google Drive.',
    'Файл в облаке',
    'Содержимое находится только в облаке, а не на этом компьютере:'#13#10 +
      '%s'#13#10#13#10 +
      'Чтобы открыть его, нужно скачать его целиком. Скачать сейчас?',
    'Google Drive не сообщает, есть ли содержимое уже на этом компьютере:'#13#10 +
      '%s'#13#10#13#10 +
      'Возможно, его придётся скачать целиком. Продолжить?',
    'В выбранных папках есть файлы (количество: %s, %s), содержимое которых находится или может ' +
      'находиться только в облаке.'#13#10#13#10 +
      'Да: скачать и включить их.'#13#10 +
      'Нет: продолжить без них.'#13#10 +
      'Отмена: не начинать.',
    'Всегда скачивать без вопроса',
    'Скачивание из облака...',
    'Спрашивать перед скачиванием больших файлов, которые есть только в облаке',
    'Не удалось скачать файл из облака. Проверьте подключение к Интернету и запущена ли программа ' +
      'синхронизации, затем повторите попытку.',
    'Меню «Файл» и вкладка недавних файлов открывают папки OneDrive, Dropbox и Google Drive на этом ' +
      'компьютере. Перед чтением файла, который есть только в облаке, FastFile сообщает его размер и ' +
      'скачивает его с показом хода выполнения и кнопкой отмены.',
    'Открывает файл из папок OneDrive, Dropbox или Google Drive на этом компьютере.']);
  Put(alKorean, [
    '동기화된 클라우드 폴더',
    '이 컴퓨터에서 OneDrive, Dropbox 또는 Google Drive 폴더를 찾을 수 없습니다.',
    '클라우드 파일',
    '내용이 클라우드에만 있고 이 컴퓨터에는 없습니다:'#13#10 +
      '%s'#13#10#13#10 +
      '열려면 전체를 다운로드해야 합니다. 지금 다운로드할까요?',
    'Google Drive는 내용이 이 컴퓨터에 이미 있는지 알려 주지 않습니다:'#13#10 +
      '%s'#13#10#13#10 +
      '전체를 다운로드해야 할 수 있습니다. 계속할까요?',
    '선택한 폴더에 내용이 클라우드에만 있거나 그럴 수 있는 파일이 %s개(%s) 있습니다.'#13#10#13#10 +
      '예: 다운로드하여 포함합니다.'#13#10 +
      '아니요: 해당 파일 없이 계속합니다.'#13#10 +
      '취소: 시작하지 않습니다.',
    '항상 묻지 않고 다운로드',
    '클라우드에서 다운로드 중...',
    '클라우드에만 있는 큰 파일을 다운로드하기 전에 묻기',
    '클라우드에서 파일을 다운로드할 수 없습니다. 인터넷 연결과 동기화 프로그램이 실행 중인지 확인한 후 다시 시도하세요.',
    '파일 메뉴와 최근 파일 탭에서 이 컴퓨터의 OneDrive, Dropbox, Google Drive 폴더를 열 수 있습니다. 클라우드에만 있는 파일을 읽기 전에 FastFile은 ' +
      '크기를 알려 주고 진행률과 취소 버튼을 표시하며 다운로드합니다.',
    '이 컴퓨터의 OneDrive, Dropbox 또는 Google Drive 폴더에서 파일을 엽니다.']);
  Put(alDutch, [
    'Gesynchroniseerde cloudmappen',
    'Er is op deze computer geen map van OneDrive, Dropbox of Google Drive gevonden.',
    'Bestand in de cloud',
    'De inhoud staat alleen in de cloud, niet op deze computer:'#13#10 +
      '%s'#13#10#13#10 +
      'Om te openen moet alles worden gedownload. Nu downloaden?',
    'Google Drive geeft niet aan of de inhoud al op deze computer staat:'#13#10 +
      '%s'#13#10#13#10 +
      'Mogelijk moet alles worden gedownload. Doorgaan?',
    'De gekozen mappen bevatten %s bestanden (%s) waarvan de inhoud alleen in de cloud staat of kan ' +
      'staan.'#13#10#13#10 +
      'Ja: downloaden en opnemen.'#13#10 +
      'Nee: zonder deze bestanden doorgaan.'#13#10 +
      'Annuleren: niet beginnen.',
    'Altijd downloaden zonder te vragen',
    'Downloaden uit de cloud...',
    'Vragen voordat grote bestanden worden gedownload die alleen in de cloud staan',
    'Het bestand kon niet uit de cloud worden gedownload. Controleer de internetverbinding en of het ' +
      'synchronisatieprogramma actief is en probeer het opnieuw.',
    'Het menu Bestand en het tabblad met recente bestanden openen de mappen van OneDrive, Dropbox en ' +
      'Google Drive op deze computer. Voordat een bestand wordt gelezen dat alleen in de cloud staat, ' +
      'meldt FastFile de grootte en downloadt het met voortgang en Annuleren.',
    'Opent een bestand uit de mappen van OneDrive, Dropbox of Google Drive op deze computer.']);
  Put(alTurkish, [
    'Eşitlenen bulut klasörleri',
    'Bu bilgisayarda OneDrive, Dropbox veya Google Drive klasörü bulunamadı.',
    'Buluttaki dosya',
    'İçerik yalnızca bulutta, bu bilgisayarda değil:'#13#10 +
      '%s'#13#10#13#10 +
      'Açmak için tamamının indirilmesi gerekiyor. Şimdi indirilsin mi?',
    'Google Drive, içeriğin bu bilgisayarda olup olmadığını bildirmiyor:'#13#10 +
      '%s'#13#10#13#10 +
      'Tamamının indirilmesi gerekebilir. Devam edilsin mi?',
    'Seçilen klasörlerde, içeriği yalnızca bulutta olan veya olabilecek %s dosya (%s) var.'#13#10#13#10 +
      'Evet: indir ve dahil et.'#13#10 +
      'Hayır: bunlar olmadan devam et.'#13#10 +
      'İptal: başlatma.',
    'Her zaman sormadan indir',
    'Buluttan indiriliyor...',
    'Yalnızca bulutta olan büyük dosyaları indirmeden önce sor',
    'Dosya buluttan indirilemedi. İnternet bağlantısını ve eşitleme programının çalıştığını kontrol edip ' +
      'yeniden deneyin.',
    'Dosya menüsü ve son dosyalar sekmesi, bu bilgisayardaki OneDrive, Dropbox ve Google Drive ' +
      'klasörlerini açar. Yalnızca bulutta olan bir dosyayı okumadan önce FastFile boyutunu bildirir ve ' +
      'dosyayı ilerleme ve İptal düğmesiyle indirir.',
    'Bu bilgisayardaki OneDrive, Dropbox veya Google Drive klasörlerinden dosya açar.']);
  Put(alUkrainian, [
    'Синхронізовані хмарні папки',
    'На цьому комп''ютері не знайдено папок OneDrive, Dropbox або Google Drive.',
    'Файл у хмарі',
    'Вміст є лише у хмарі, а не на цьому комп''ютері:'#13#10 +
      '%s'#13#10#13#10 +
      'Щоб відкрити його, потрібно завантажити його повністю. Завантажити зараз?',
    'Google Drive не повідомляє, чи вміст уже є на цьому комп''ютері:'#13#10 +
      '%s'#13#10#13#10 +
      'Можливо, його доведеться завантажити повністю. Продовжити?',
    'У вибраних папках є файли (кількість: %s, %s), вміст яких є або може бути лише у хмарі.'#13#10#13#10 +
      'Так: завантажити та включити їх.'#13#10 +
      'Ні: продовжити без них.'#13#10 +
      'Скасувати: не починати.',
    'Завжди завантажувати без запитання',
    'Завантаження з хмари...',
    'Запитувати перед завантаженням великих файлів, які є лише у хмарі',
    'Не вдалося завантажити файл із хмари. Перевірте підключення до Інтернету та чи запущено програму ' +
      'синхронізації, і спробуйте ще раз.',
    'Меню «Файл» і вкладка нещодавніх файлів відкривають папки OneDrive, Dropbox і Google Drive на цьому ' +
      'комп''ютері. Перед читанням файлу, який є лише у хмарі, FastFile повідомляє його розмір і завантажує ' +
      'його з показом перебігу та кнопкою скасування.',
    'Відкриває файл із папок OneDrive, Dropbox або Google Drive на цьому комп''ютері.']);
  Put(alThai, [
    'โฟลเดอร์คลาวด์ที่ซิงค์',
    'ไม่พบโฟลเดอร์ OneDrive, Dropbox หรือ Google Drive ในคอมพิวเตอร์เครื่องนี้',
    'ไฟล์ในคลาวด์',
    'เนื้อหาอยู่ในคลาวด์เท่านั้น ไม่ได้อยู่ในคอมพิวเตอร์เครื่องนี้:'#13#10 +
      '%s'#13#10#13#10 +
      'ต้องดาวน์โหลดทั้งหมดก่อนจึงจะเปิดได้ ดาวน์โหลดตอนนี้หรือไม่',
    'Google Drive ไม่ได้แจ้งว่าเนื้อหาอยู่ในคอมพิวเตอร์เครื่องนี้แล้วหรือไม่:'#13#10 +
      '%s'#13#10#13#10 +
      'อาจต้องดาวน์โหลดทั้งหมด ดำเนินการต่อหรือไม่',
    'โฟลเดอร์ที่เลือกมี %s ไฟล์ (%s) ที่เนื้อหาอยู่หรืออาจอยู่ในคลาวด์เท่านั้น'#13#10#13#10 +
      'ใช่: ดาวน์โหลดและรวมไฟล์เหล่านี้'#13#10 +
      'ไม่: ดำเนินการต่อโดยไม่มีไฟล์เหล่านี้'#13#10 +
      'ยกเลิก: ไม่เริ่ม',
    'ดาวน์โหลดเสมอโดยไม่ต้องถาม',
    'กำลังดาวน์โหลดจากคลาวด์...',
    'ถามก่อนดาวน์โหลดไฟล์ขนาดใหญ่ที่อยู่ในคลาวด์เท่านั้น',
    'ไม่สามารถดาวน์โหลดไฟล์จากคลาวด์ได้ ' +
      'ตรวจสอบการเชื่อมต่ออินเทอร์เน็ตและตรวจสอบว่าโปรแกรมซิงค์ทำงานอยู่ แล้วลองอีกครั้ง',
    'เมนูไฟล์และแท็บไฟล์ล่าสุดเปิดโฟลเดอร์ OneDrive, Dropbox และ Google Drive ในคอมพิวเตอร์เครื่องนี้ ' +
      'ก่อนอ่านไฟล์ที่อยู่ในคลาวด์เท่านั้น FastFile จะแจ้งขนาดและดาวน์โหลดพร้อมแสดงความคืบหน้าและปุ่มยกเลิก',
    'เปิดไฟล์จากโฟลเดอร์ OneDrive, Dropbox หรือ Google Drive ในคอมพิวเตอร์เครื่องนี้']);
  Put(alGreek, [
    'Συγχρονισμένοι φάκελοι cloud',
    'Δεν βρέθηκε φάκελος του OneDrive, του Dropbox ή του Google Drive σε αυτόν τον υπολογιστή.',
    'Αρχείο στο cloud',
    'Το περιεχόμενο βρίσκεται μόνο στο cloud, όχι σε αυτόν τον υπολογιστή:'#13#10 +
      '%s'#13#10#13#10 +
      'Για να ανοίξει, πρέπει να ληφθεί ολόκληρο. Λήψη τώρα;',
    'Το Google Drive δεν δηλώνει αν το περιεχόμενο βρίσκεται ήδη σε αυτόν τον υπολογιστή:'#13#10 +
      '%s'#13#10#13#10 +
      'Ίσως χρειαστεί να ληφθεί ολόκληρο. Συνέχεια;',
    'Οι επιλεγμένοι φάκελοι έχουν %s αρχεία (%s) των οποίων το περιεχόμενο βρίσκεται, ή μπορεί να ' +
      'βρίσκεται, μόνο στο cloud.'#13#10#13#10 +
      'Ναι: λήψη και συμπερίληψή τους.'#13#10 +
      'Όχι: συνέχεια χωρίς αυτά.'#13#10 +
      'Άκυρο: να μην ξεκινήσει.',
    'Λήψη πάντα χωρίς ερώτηση',
    'Λήψη από το cloud...',
    'Ερώτηση πριν από τη λήψη μεγάλων αρχείων που βρίσκονται μόνο στο cloud',
    'Δεν ήταν δυνατή η λήψη του αρχείου από το cloud. Ελέγξτε τη σύνδεση στο Διαδίκτυο και αν εκτελείται ' +
      'το πρόγραμμα συγχρονισμού και δοκιμάστε ξανά.',
    'Το μενού Αρχείο και η καρτέλα πρόσφατων αρχείων ανοίγουν τους φακέλους του OneDrive, του Dropbox ' +
      'και του Google Drive αυτού του υπολογιστή. Πριν διαβάσει ένα αρχείο που βρίσκεται μόνο στο cloud, ' +
      'το FastFile δηλώνει το μέγεθός του και το κατεβάζει με πρόοδο και Άκυρο.',
    'Ανοίγει ένα αρχείο από τους φακέλους του OneDrive, του Dropbox ή του Google Drive αυτού του ' +
      'υπολογιστή.']);
  Put(alNorwegian, [
    'Synkroniserte skymapper',
    'Fant ingen mappe for OneDrive, Dropbox eller Google Drive på denne datamaskinen.',
    'Fil i skyen',
    'Innholdet finnes bare i skyen, ikke på denne datamaskinen:'#13#10 +
      '%s'#13#10#13#10 +
      'Alt må lastes ned for å åpnes. Laste ned nå?',
    'Google Drive oppgir ikke om innholdet allerede er på denne datamaskinen:'#13#10 +
      '%s'#13#10#13#10 +
      'Det kan hende at alt må lastes ned. Fortsette?',
    'De valgte mappene har %s filer (%s) der innholdet bare finnes, eller kan finnes, i skyen.'#13#10#13#10 +
      'Ja: last dem ned og ta dem med.'#13#10 +
      'Nei: fortsett uten dem.'#13#10 +
      'Avbryt: ikke start.',
    'Last alltid ned uten å spørre',
    'Laster ned fra skyen...',
    'Spør før nedlasting av store filer som bare finnes i skyen',
    'Filen kunne ikke lastes ned fra skyen. Kontroller Internett-tilkoblingen og at ' +
      'synkroniseringsprogrammet kjører, og prøv igjen.',
    'Fil-menyen og fanen med nylige filer åpner mappene for OneDrive, Dropbox og Google Drive på denne ' +
      'datamaskinen. Før en fil som bare finnes i skyen leses, oppgir FastFile størrelsen og laster den ' +
      'ned med fremdrift og Avbryt.',
    'Åpner en fil fra mappene for OneDrive, Dropbox eller Google Drive på denne datamaskinen.']);
  Put(alSwedish, [
    'Synkroniserade molnmappar',
    'Ingen mapp för OneDrive, Dropbox eller Google Drive hittades på den här datorn.',
    'Fil i molnet',
    'Innehållet finns bara i molnet, inte på den här datorn:'#13#10 +
      '%s'#13#10#13#10 +
      'Allt måste hämtas för att kunna öppnas. Hämta nu?',
    'Google Drive anger inte om innehållet redan finns på den här datorn:'#13#10 +
      '%s'#13#10#13#10 +
      'Allt kan behöva hämtas. Fortsätta?',
    'De valda mapparna har %s filer (%s) vars innehåll bara finns, eller kan finnas, i molnet.'#13#10#13#10 +
      'Ja: hämta dem och ta med dem.'#13#10 +
      'Nej: fortsätt utan dem.'#13#10 +
      'Avbryt: starta inte.',
    'Hämta alltid utan att fråga',
    'Hämtar från molnet...',
    'Fråga innan stora filer som bara finns i molnet hämtas',
    'Filen kunde inte hämtas från molnet. Kontrollera internetanslutningen och att ' +
      'synkroniseringsprogrammet körs och försök igen.',
    'Arkiv-menyn och fliken med senaste filer öppnar mapparna för OneDrive, Dropbox och Google Drive på ' +
      'den här datorn. Innan en fil som bara finns i molnet läses anger FastFile storleken och hämtar den ' +
      'med förlopp och Avbryt.',
    'Öppnar en fil från mapparna för OneDrive, Dropbox eller Google Drive på den här datorn.']);
  Put(alDanish, [
    'Synkroniserede skymapper',
    'Der blev ikke fundet nogen mappe til OneDrive, Dropbox eller Google Drive på denne computer.',
    'Fil i skyen',
    'Indholdet findes kun i skyen, ikke på denne computer:'#13#10 +
      '%s'#13#10#13#10 +
      'Det hele skal hentes for at kunne åbnes. Hent nu?',
    'Google Drive oplyser ikke, om indholdet allerede er på denne computer:'#13#10 +
      '%s'#13#10#13#10 +
      'Det kan være nødvendigt at hente det hele. Fortsæt?',
    'De valgte mapper har %s filer (%s), hvis indhold kun findes, eller kan findes, i skyen.'#13#10#13#10 +
      'Ja: hent dem, og tag dem med.'#13#10 +
      'Nej: fortsæt uden dem.'#13#10 +
      'Annuller: start ikke.',
    'Hent altid uden at spørge',
    'Henter fra skyen...',
    'Spørg før hentning af store filer, der kun findes i skyen',
    'Filen kunne ikke hentes fra skyen. Kontrollér internetforbindelsen, og at synkroniseringsprogrammet ' +
      'kører, og prøv igen.',
    'Menuen Filer og fanen med seneste filer åbner mapperne til OneDrive, Dropbox og Google Drive på ' +
      'denne computer. Før en fil, der kun findes i skyen, læses, oplyser FastFile størrelsen og henter ' +
      'den med status og Annuller.',
    'Åbner en fil fra mapperne til OneDrive, Dropbox eller Google Drive på denne computer.']);
  Put(alIcelandic, [
    'Samstilltar skýjamöppur',
    'Engin mappa fyrir OneDrive, Dropbox eða Google Drive fannst á þessari tölvu.',
    'Skrá í skýinu',
    'Innihaldið er aðeins í skýinu, ekki á þessari tölvu:'#13#10 +
      '%s'#13#10#13#10 +
      'Sækja þarf það í heild til að opna það. Sækja núna?',
    'Google Drive gefur ekki upp hvort innihaldið er þegar á þessari tölvu:'#13#10 +
      '%s'#13#10#13#10 +
      'Hugsanlega þarf að sækja það í heild. Halda áfram?',
    'Í völdu möppunum eru skrár (fjöldi: %s, %s) sem hafa innihald sem er, eða gæti verið, aðeins í ' +
      'skýinu.'#13#10#13#10 +
      'Já: sækja þær og hafa með.'#13#10 +
      'Nei: halda áfram án þeirra.'#13#10 +
      'Hætta við: byrja ekki.',
    'Sækja alltaf án þess að spyrja',
    'Sæki úr skýinu...',
    'Spyrja áður en stórar skrár sem eru aðeins í skýinu eru sóttar',
    'Ekki tókst að sækja skrána úr skýinu. Athugaðu nettenginguna og hvort samstillingarforritið er í ' +
      'gangi og reyndu aftur.',
    'Skráarvalmyndin og flipinn með nýlegum skrám opna möppur OneDrive, Dropbox og Google Drive á ' +
      'þessari tölvu. Áður en skrá sem er aðeins í skýinu er lesin gefur FastFile upp stærð hennar og ' +
      'sækir hana með framvindu og hnappi til að hætta við.',
    'Opnar skrá úr möppum OneDrive, Dropbox eða Google Drive á þessari tölvu.']);
  Put(alFinnish, [
    'Synkronoidut pilvikansiot',
    'Tästä tietokoneesta ei löytynyt OneDrive-, Dropbox- tai Google Drive -kansiota.',
    'Tiedosto pilvessä',
    'Sisältö on vain pilvessä, ei tässä tietokoneessa:'#13#10 +
      '%s'#13#10#13#10 +
      'Se on ladattava kokonaan, jotta sen voi avata. Ladataanko nyt?',
    'Google Drive ei ilmoita, onko sisältö jo tässä tietokoneessa:'#13#10 +
      '%s'#13#10#13#10 +
      'Se on ehkä ladattava kokonaan. Jatketaanko?',
    'Valituissa kansioissa on tiedostoja (määrä: %s, %s), joiden sisältö on tai saattaa olla vain ' +
      'pilvessä.'#13#10#13#10 +
      'Kyllä: lataa ja ota mukaan.'#13#10 +
      'Ei: jatka ilman niitä.'#13#10 +
      'Peruuta: älä aloita.',
    'Lataa aina kysymättä',
    'Ladataan pilvestä...',
    'Kysy ennen vain pilvessä olevien suurten tiedostojen lataamista',
    'Tiedostoa ei voitu ladata pilvestä. Tarkista Internet-yhteys ja että synkronointiohjelma on ' +
      'käynnissä, ja yritä uudelleen.',
    'Tiedosto-valikko ja viimeisimpien tiedostojen välilehti avaavat tämän tietokoneen OneDrive-, ' +
      'Dropbox- ja Google Drive -kansiot. Ennen vain pilvessä olevan tiedoston lukemista FastFile ' +
      'ilmoittaa sen koon ja lataa sen näyttäen edistymisen ja Peruuta-painikkeen.',
    'Avaa tiedoston tämän tietokoneen OneDrive-, Dropbox- tai Google Drive -kansioista.']);
  Put(alVietnamese, [
    'Thư mục đám mây đã đồng bộ',
    'Không tìm thấy thư mục OneDrive, Dropbox hoặc Google Drive trên máy tính này.',
    'Tệp trên đám mây',
    'Nội dung chỉ có trên đám mây, không có trên máy tính này:'#13#10 +
      '%s'#13#10#13#10 +
      'Cần tải xuống toàn bộ để mở. Tải xuống ngay?',
    'Google Drive không cho biết nội dung đã có trên máy tính này hay chưa:'#13#10 +
      '%s'#13#10#13#10 +
      'Có thể cần tải xuống toàn bộ. Tiếp tục?',
    'Các thư mục đã chọn có %s tệp (%s) mà nội dung chỉ có, hoặc có thể chỉ có, trên đám mây.'#13#10#13#10 +
      'Có: tải xuống và đưa vào.'#13#10 +
      'Không: tiếp tục mà không có các tệp này.'#13#10 +
      'Hủy: không bắt đầu.',
    'Luôn tải xuống mà không hỏi',
    'Đang tải xuống từ đám mây...',
    'Hỏi trước khi tải xuống tệp lớn chỉ có trên đám mây',
    'Không thể tải tệp xuống từ đám mây. Hãy kiểm tra kết nối Internet và chương trình đồng bộ có đang ' +
      'chạy không, rồi thử lại.',
    'Menu Tệp và thẻ tệp gần đây mở các thư mục OneDrive, Dropbox và Google Drive trên máy tính này. ' +
      'Trước khi đọc một tệp chỉ có trên đám mây, FastFile cho biết kích thước và tải tệp xuống kèm tiến ' +
      'trình và nút Hủy.',
    'Mở một tệp từ các thư mục OneDrive, Dropbox hoặc Google Drive trên máy tính này.']);
end;

end.
