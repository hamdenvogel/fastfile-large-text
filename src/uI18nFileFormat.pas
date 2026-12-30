unit uI18nFileFormat;

{ Codificacao e fim de linha: textos dos avisos, da opcao para arquivos so com ASCII e do bloco
  de ajuda da versao, nos 30 idiomas. Uma tabela por idioma, na ordem de cFFmtKeys. }

interface

uses
  uI18n;

type
  TFFmtPut = reference to procedure(ALang: TAppLanguage; const AKey, AText: string);

procedure AddFileFormatTexts(const APut: TFFmtPut);

implementation

const
  cHelpKey = 'FF_HELP.RecentFeaturesBlock13';
  cHelpVersions = ' (v3.0.5.292 '#$2013' v3.0.5.300)';
  cHelpItems = 7;

  cFFmtKeys: array[0..12] of string = (
    'FileFormat.Menu.AsciiFiles',
    'FileFormat.AsciiFiles.On',
    'FileFormat.AsciiFiles.Off',
    'FileFormat.Convert.Lost',
    'FileFormat.Convert.Bad',
    'FileFormat.Convert.Ask',
    'FileFormat.Convert.Cancelled',
    'FileFormat.Edit.NoChar',
    'FileFormat.Edit.ViewDiffers',
    'FileFormat.CS.Japanese',
    'FileFormat.CS.ChineseSimplified',
    'FileFormat.CS.Korean',
    'FileFormat.CS.ChineseTraditional');

  { Os ultimos 8: titulo e itens da ajuda. }
  cEnglish: array[0..20] of string = (
    'Use it also for existing files with only &ASCII',
    'Files with only ASCII now open as %s.',
    'Files with only ASCII open as ANSI.',
    '%s characters do not exist in %s (the first one is on line %s). They would be replaced by a sim' +
      'ilar letter or by "?".',
    '%s parts of the file are not valid in %s (the first one is on line %s). They would be replaced ' +
      'by a substitute character.',
    'The file has not been changed yet. Replace it anyway?',
    'Conversion cancelled. The file was not changed.',
    'The character "%s" does not exist in the encoding of this file (%s). Nothing was saved. To use ' +
      'it, convert the file to UTF-8 first: %s.',
    'The file is shown as %s, but its encoding is %s. Saving would damage it. Choose the right encod' +
      'ing in the view list and edit again.',
    'Japanese',
    'Simplified Chinese',
    'Korean',
    'Traditional Chinese',
    'RECENT UPDATES',
    'New files: the default encoding and line ending are now applied. UTF-16, regional character set' +
      's and ANSI are also available.',
    'Converting encoding or line endings shows the percentage, can be cancelled and warns before los' +
      'ing characters.',
    'A character that the file encoding does not have is no longer saved as "?".',
    'FastMerge: color legend, compare by key, column rules, three-way merge, patch, export of the di' +
      'fferences and undo of saves.',
    'Recent files: file operations and AI chat. Split and merge have new screens.',
    'Find: one row for each occurrence and "Go to beginning". The filter also works in Instant Open.',
    'The main toolbar can be customized. One edited line can become several.');

  cPortuguese: array[0..20] of string = (
    'Usar também em arquivos existentes só com &ASCII',
    'Arquivos só com ASCII agora abrem como %s.',
    'Arquivos só com ASCII abrem como ANSI.',
    '%s caracteres não existem em %s (o primeiro está na linha %s). Eles seriam trocados por uma let' +
      'ra parecida ou por "?".',
    '%s trechos do arquivo não são válidos em %s (o primeiro está na linha %s). Eles seriam trocados' +
      ' por um caractere substituto.',
    'O arquivo ainda não foi alterado. Substituir mesmo assim?',
    'Conversão cancelada. O arquivo não foi alterado.',
    'O caractere "%s" não existe na codificação deste arquivo (%s). Nada foi gravado. Para usá-lo, c' +
      'onverta antes o arquivo para UTF-8: %s.',
    'O arquivo está sendo mostrado como %s, mas a codificação dele é %s. Gravar iria danificá-lo. Es' +
      'colha a codificação certa na lista de visualização e edite de novo.',
    'Japonês',
    'Chinês simplificado',
    'Coreano',
    'Chinês tradicional',
    'ATUALIZAÇÕES RECENTES',
    'Arquivos novos: a codificação e o final de linha padrão agora são aplicados. Há também UTF-16, ' +
      'conjuntos regionais e ANSI.',
    'Converter codificação ou final de linha mostra a porcentagem, pode ser cancelado e avisa antes ' +
      'de perder caracteres.',
    'Um caractere que a codificação do arquivo não tem não é mais gravado como "?".',
    'FastMerge: legenda de cores, comparar por chave, regras de colunas, três vias, patch, exportar ' +
      'as diferenças e desfazer gravações.',
    'Arquivos recentes: operações com o arquivo e conversa com a IA. Dividir e mesclar têm telas nov' +
      'as.',
    'Localizar: uma linha para cada ocorrência e "Ir para o início". O filtro também funciona na abe' +
      'rtura instantânea.',
    'A barra principal pode ser personalizada. Uma linha editada pode virar várias.');

  cSpanish: array[0..20] of string = (
    'Usarla también en archivos existentes solo con &ASCII',
    'Los archivos solo con ASCII ahora se abren como %s.',
    'Los archivos solo con ASCII se abren como ANSI.',
    '%s caracteres no existen en %s (el primero está en la línea %s). Se sustituirían por una letra ' +
      'parecida o por "?".',
    '%s partes del archivo no son válidas en %s (la primera está en la línea %s). Se sustituirían po' +
      'r un carácter de reemplazo.',
    'El archivo aún no se ha modificado. ¿Reemplazarlo de todos modos?',
    'Conversión cancelada. El archivo no se modificó.',
    'El carácter "%s" no existe en la codificación de este archivo (%s). No se guardó nada. Para usa' +
      'rlo, convierta antes el archivo a UTF-8: %s.',
    'El archivo se muestra como %s, pero su codificación es %s. Guardar lo dañaría. Elija la codific' +
      'ación correcta en la lista de vista y edite de nuevo.',
    'Japonés',
    'Chino simplificado',
    'Coreano',
    'Chino tradicional',
    'ACTUALIZACIONES RECIENTES',
    'Archivos nuevos: la codificación y el final de línea predeterminados ahora se aplican. También ' +
      'hay UTF-16, juegos regionales y ANSI.',
    'Convertir la codificación o el final de línea muestra el porcentaje, se puede cancelar y avisa ' +
      'antes de perder caracteres.',
    'Un carácter que la codificación del archivo no tiene ya no se guarda como "?".',
    'FastMerge: leyenda de colores, comparar por clave, reglas de columnas, tres vías, parche, expor' +
      'tar las diferencias y deshacer guardados.',
    'Archivos recientes: operaciones con el archivo y chat con la IA. Dividir y combinar tienen pant' +
      'allas nuevas.',
    'Buscar: una fila por cada aparición e "Ir al inicio". El filtro también funciona en la apertura' +
      ' instantánea.',
    'La barra principal se puede personalizar. Una línea editada puede convertirse en varias.');

  cFrench: array[0..20] of string = (
    'L''utiliser aussi pour les fichiers existants en &ASCII seul',
    'Les fichiers en ASCII seul s''ouvrent désormais en %s.',
    'Les fichiers en ASCII seul s''ouvrent en ANSI.',
    '%s caractères n''existent pas en %s (le premier est à la ligne %s). Ils seraient remplacés par u' +
      'ne lettre proche ou par « ? ».',
    '%s parties du fichier ne sont pas valides en %s (la première est à la ligne %s). Elles seraient' +
      ' remplacées par un caractère de substitution.',
    'Le fichier n''a pas encore été modifié. Le remplacer quand même ?',
    'Conversion annulée. Le fichier n''a pas été modifié.',
    'Le caractère « %s » n''existe pas dans l''encodage de ce fichier (%s). Rien n''a été enregistré. P' +
      'our l''utiliser, convertissez d''abord le fichier en UTF-8 : %s.',
    'Le fichier est affiché en %s, mais son encodage est %s. L''enregistrer l''endommagerait. Choisiss' +
      'ez le bon encodage dans la liste d''affichage et modifiez à nouveau.',
    'Japonais',
    'Chinois simplifié',
    'Coréen',
    'Chinois traditionnel',
    'MISES À JOUR RÉCENTES',
    'Nouveaux fichiers : l''encodage et la fin de ligne par défaut sont maintenant appliqués. UTF-16,' +
      ' jeux régionaux et ANSI sont aussi proposés.',
    'La conversion de l''encodage ou des fins de ligne affiche le pourcentage, peut être annulée et a' +
      'vertit avant de perdre des caractères.',
    'Un caractère absent de l''encodage du fichier n''est plus enregistré sous la forme « ? ».',
    'FastMerge : légende des couleurs, comparaison par clé, règles de colonnes, trois voies, patch, ' +
      'export des différences et annulation des enregistrements.',
    'Fichiers récents : opérations sur le fichier et discussion avec l''IA. Nouveaux écrans pour divi' +
      'ser et fusionner.',
    'Rechercher : une ligne par occurrence et « Aller au début ». Le filtre fonctionne aussi avec ' +
      'l''ouverture instantanée.',
    'La barre principale est personnalisable. Une ligne modifiée peut en devenir plusieurs.');

  cGerman: array[0..20] of string = (
    'Auch für vorhandene Dateien nur mit &ASCII verwenden',
    'Dateien nur mit ASCII werden jetzt als %s geöffnet.',
    'Dateien nur mit ASCII werden als ANSI geöffnet.',
    '%s Zeichen gibt es in %s nicht (das erste in Zeile %s). Sie würden durch einen ähnlichen Buchst' +
      'aben oder durch "?" ersetzt.',
    '%s Stellen der Datei sind in %s ungültig (die erste in Zeile %s). Sie würden durch ein Ersatzze' +
      'ichen ersetzt.',
    'Die Datei wurde noch nicht geändert. Trotzdem ersetzen?',
    'Konvertierung abgebrochen. Die Datei wurde nicht geändert.',
    'Das Zeichen "%s" gibt es in der Kodierung dieser Datei (%s) nicht. Es wurde nichts gespeichert.' +
      ' Konvertieren Sie die Datei zuerst in UTF-8, um es zu verwenden: %s.',
    'Die Datei wird als %s angezeigt, ihre Kodierung ist aber %s. Speichern würde sie beschädigen. W' +
      'ählen Sie in der Ansichtsliste die richtige Kodierung und bearbeiten Sie erneut.',
    'Japanisch',
    'Chinesisch (vereinfacht)',
    'Koreanisch',
    'Chinesisch (traditionell)',
    'AKTUELLE UPDATES',
    'Neue Dateien: Standardkodierung und Standard-Zeilenende werden jetzt angewendet. Auch UTF-16, r' +
      'egionale Zeichensätze und ANSI sind wählbar.',
    'Das Konvertieren von Kodierung oder Zeilenenden zeigt den Fortschritt, lässt sich abbrechen und' +
      ' warnt, bevor Zeichen verloren gehen.',
    'Ein Zeichen, das die Kodierung der Datei nicht kennt, wird nicht mehr als "?" gespeichert.',
    'FastMerge: Farblegende, Vergleich nach Schlüssel, Spaltenregeln, Drei-Wege-Merge, Patch, Export' +
      ' der Unterschiede und Rückgängigmachen von Speicherungen.',
    'Zuletzt verwendete Dateien: Dateioperationen und KI-Chat. Neue Ansichten zum Teilen und Zusamme' +
      'nführen.',
    'Suchen: eine Zeile je Treffer und "Zum Anfang". Der Filter funktioniert auch beim Sofortöffnen.',
    'Die Hauptleiste ist anpassbar. Aus einer bearbeiteten Zeile können mehrere werden.');

  cItalian: array[0..20] of string = (
    'Usala anche per i file esistenti solo con &ASCII',
    'I file solo con ASCII ora si aprono come %s.',
    'I file solo con ASCII si aprono come ANSI.',
    '%s caratteri non esistono in %s (il primo è alla riga %s). Verrebbero sostituiti da una lettera' +
      ' simile o da "?".',
    '%s parti del file non sono valide in %s (la prima è alla riga %s). Verrebbero sostituite da un ' +
      'carattere sostitutivo.',
    'Il file non è ancora stato modificato. Sostituirlo comunque?',
    'Conversione annullata. Il file non è stato modificato.',
    'Il carattere "%s" non esiste nella codifica di questo file (%s). Non è stato salvato nulla. Per' +
      ' usarlo, converti prima il file in UTF-8: %s.',
    'Il file è mostrato come %s, ma la sua codifica è %s. Salvarlo lo danneggerebbe. Scegli la codif' +
      'ica corretta nell''elenco di visualizzazione e modifica di nuovo.',
    'Giapponese',
    'Cinese semplificato',
    'Coreano',
    'Cinese tradizionale',
    'AGGIORNAMENTI RECENTI',
    'Nuovi file: la codifica e il fine riga predefiniti ora vengono applicati. Sono disponibili anch' +
      'e UTF-16, set regionali e ANSI.',
    'La conversione della codifica o dei fine riga mostra la percentuale, si può annullare e avvisa ' +
      'prima di perdere caratteri.',
    'Un carattere che la codifica del file non ha non viene più salvato come "?".',
    'FastMerge: legenda dei colori, confronto per chiave, regole di colonna, tre vie, patch, esporta' +
      'zione delle differenze e annullamento dei salvataggi.',
    'File recenti: operazioni sul file e chat con l''IA. Dividere e unire hanno nuove schermate.',
    'Trova: una riga per ogni occorrenza e "Vai all''inizio". Il filtro funziona anche con l''apertura' +
      ' istantanea.',
    'La barra principale è personalizzabile. Una riga modificata può diventare più righe.');

  cPolish: array[0..20] of string = (
    'Używaj też dla istniejących plików zawierających tylko &ASCII',
    'Pliki zawierające tylko ASCII są teraz otwierane jako %s.',
    'Pliki zawierające tylko ASCII są otwierane jako ANSI.',
    'Liczba znaków, których nie ma w docelowym kodowaniu: %s (%s; pierwszy w wierszu %s). Zostałyby ' +
      'zastąpione podobną literą lub znakiem "?".',
    'Liczba nieprawidłowych fragmentów pliku: %s (kodowanie %s; pierwszy w wierszu %s). Zostałyby za' +
      'stąpione znakiem zastępczym.',
    'Plik nie został jeszcze zmieniony. Czy mimo to go zastąpić?',
    'Konwersja anulowana. Plik nie został zmieniony.',
    'Znak "%s" nie istnieje w kodowaniu tego pliku (%s). Nic nie zapisano. Aby go użyć, najpierw prz' +
      'ekonwertuj plik do UTF-8: %s.',
    'Plik jest wyświetlany jako %s, ale jego kodowanie to %s. Zapis uszkodziłby plik. Wybierz właści' +
      'we kodowanie na liście widoku i edytuj ponownie.',
    'Japoński',
    'Chiński uproszczony',
    'Koreański',
    'Chiński tradycyjny',
    'OSTATNIE AKTUALIZACJE',
    'Nowe pliki: domyślne kodowanie i zakończenie linii są teraz stosowane. Dostępne są też UTF-16, ' +
      'zestawy regionalne i ANSI.',
    'Konwersja kodowania lub zakończeń linii pokazuje procent, można ją anulować i ostrzega przed ut' +
      'ratą znaków.',
    'Znak, którego nie ma w kodowaniu pliku, nie jest już zapisywany jako "?".',
    'FastMerge: legenda kolorów, porównanie według klucza, reguły kolumn, scalanie trójstronne, łatk' +
      'i, eksport różnic i cofanie zapisów.',
    'Ostatnie pliki: operacje na pliku i czat z AI. Dzielenie i scalanie mają nowe ekrany.',
    'Znajdź: osobny wiersz dla każdego wystąpienia i "Przejdź do początku". Filtr działa też przy na' +
      'tychmiastowym otwarciu.',
    'Główny pasek można dostosować. Jedna edytowana linia może stać się kilkoma.');

  cPortuguesePT: array[0..20] of string = (
    'Usar também em ficheiros existentes só com &ASCII',
    'Os ficheiros só com ASCII abrem agora como %s.',
    'Os ficheiros só com ASCII abrem como ANSI.',
    '%s caracteres não existem em %s (o primeiro está na linha %s). Seriam substituídos por uma letr' +
      'a parecida ou por "?".',
    '%s partes do ficheiro não são válidas em %s (a primeira está na linha %s). Seriam substituídas ' +
      'por um carácter de substituição.',
    'O ficheiro ainda não foi alterado. Substituir mesmo assim?',
    'Conversão cancelada. O ficheiro não foi alterado.',
    'O carácter "%s" não existe na codificação deste ficheiro (%s). Nada foi guardado. Para o usar, ' +
      'converta primeiro o ficheiro para UTF-8: %s.',
    'O ficheiro está a ser mostrado como %s, mas a sua codificação é %s. Guardar iria danificá-lo. E' +
      'scolha a codificação certa na lista de visualização e edite novamente.',
    'Japonês',
    'Chinês simplificado',
    'Coreano',
    'Chinês tradicional',
    'ATUALIZAÇÕES RECENTES',
    'Ficheiros novos: a codificação e o fim de linha predefinidos são agora aplicados. Há também UTF' +
      '-16, conjuntos regionais e ANSI.',
    'Converter a codificação ou o fim de linha mostra a percentagem, pode ser cancelado e avisa ante' +
      's de perder caracteres.',
    'Um carácter que a codificação do ficheiro não tem já não é guardado como "?".',
    'FastMerge: legenda de cores, comparar por chave, regras de colunas, três vias, patch, exportar ' +
      'as diferenças e anular gravações.',
    'Ficheiros recentes: operações com o ficheiro e conversa com a IA. Dividir e unir têm ecrãs novo' +
      's.',
    'Localizar: uma linha para cada ocorrência e "Ir para o início". O filtro também funciona na abe' +
      'rtura instantânea.',
    'A barra principal pode ser personalizada. Uma linha editada pode dar origem a várias.');

  cRomanian: array[0..20] of string = (
    'Folosește și pentru fișierele existente doar cu &ASCII',
    'Fișierele doar cu ASCII se deschid acum ca %s.',
    'Fișierele doar cu ASCII se deschid ca ANSI.',
    '%s caractere nu există în %s (primul este pe linia %s). Ar fi înlocuite cu o literă asemănătoar' +
      'e sau cu "?".',
    '%s părți ale fișierului nu sunt valide în %s (prima este pe linia %s). Ar fi înlocuite cu un ca' +
      'racter substituent.',
    'Fișierul nu a fost încă modificat. Îl înlocuiți totuși?',
    'Conversie anulată. Fișierul nu a fost modificat.',
    'Caracterul "%s" nu există în codificarea acestui fișier (%s). Nu s-a salvat nimic. Pentru a-l f' +
      'olosi, convertiți mai întâi fișierul în UTF-8: %s.',
    'Fișierul este afișat ca %s, dar codificarea lui este %s. Salvarea l-ar deteriora. Alegeți codif' +
      'icarea corectă în lista de vizualizare și editați din nou.',
    'Japoneză',
    'Chineză simplificată',
    'Coreeană',
    'Chineză tradițională',
    'ACTUALIZĂRI RECENTE',
    'Fișiere noi: codificarea și terminația de linie implicite sunt acum aplicate. Există și UTF-16,' +
      ' seturi regionale și ANSI.',
    'Conversia codificării sau a terminațiilor de linie arată procentul, poate fi anulată și avertiz' +
      'ează înainte de a pierde caractere.',
    'Un caracter pe care codificarea fișierului nu îl are nu mai este salvat ca "?".',
    'FastMerge: legenda culorilor, comparare după cheie, reguli de coloane, îmbinare în trei căi, pa' +
      'tch, exportul diferențelor și anularea salvărilor.',
    'Fișiere recente: operații cu fișierul și discuție cu IA. Împărțirea și îmbinarea au ecrane noi.',
    'Căutare: un rând pentru fiecare apariție și "Mergi la început". Filtrul funcționează și la desc' +
      'hiderea instantanee.',
    'Bara principală poate fi personalizată. O linie editată poate deveni mai multe.');

  cHungarian: array[0..20] of string = (
    'Használat a csak &ASCII-t tartalmazó meglévő fájlokhoz is',
    'A csak ASCII-t tartalmazó fájlok mostantól így nyílnak meg: %s.',
    'A csak ASCII-t tartalmazó fájlok ANSI-ként nyílnak meg.',
    '%s karakter nem létezik ebben a kódolásban: %s (az első a(z) %s. sorban van). Hasonló betű vagy' +
      ' "?" kerülne a helyükre.',
    'A fájl %s része érvénytelen ebben a kódolásban: %s (az első a(z) %s. sorban van). Helyettesítő ' +
      'karakter kerülne a helyükre.',
    'A fájl még nem változott meg. Mégis lecseréli?',
    'Az átalakítás megszakítva. A fájl nem változott.',
    'A(z) "%s" karakter nem létezik a fájl kódolásában (%s). Semmi sem lett mentve. A használatához ' +
      'előbb alakítsa át a fájlt UTF-8-ra: %s.',
    'A fájl megjelenítése: %s, de a kódolása: %s. A mentés károsítaná. Válassza ki a helyes kódolást' +
      ' a nézetlistában, majd szerkessze újra.',
    'Japán',
    'Egyszerűsített kínai',
    'Koreai',
    'Hagyományos kínai',
    'FRISSÍTÉSEK',
    'Új fájlok: az alapértelmezett kódolás és sorvég mostantól érvényesül. UTF-16, regionális karakt' +
      'erkészletek és ANSI is választható.',
    'A kódolás vagy a sorvégek átalakítása mutatja a százalékot, megszakítható, és figyelmeztet, mie' +
      'lőtt karakterek vesznének el.',
    'A fájl kódolásából hiányzó karakter többé nem "?" jelként mentődik.',
    'FastMerge: színmagyarázat, összehasonlítás kulcs szerint, oszlopszabályok, háromutas egyesítés,' +
      ' patch, a különbségek exportálása és a mentések visszavonása.',
    'Legutóbbi fájlok: fájlműveletek és MI-csevegés. A felosztás és az egyesítés új képernyőt kapott' +
      '.',
    'Keresés: minden találat külön sorban, és "Ugrás az elejére". A szűrő azonnali megnyitáskor is m' +
      'űködik.',
    'A fő eszköztár testre szabható. Egy szerkesztett sorból több is lehet.');

  cCzech: array[0..20] of string = (
    'Použít také pro existující soubory obsahující jen &ASCII',
    'Soubory obsahující jen ASCII se nyní otevírají jako %s.',
    'Soubory obsahující jen ASCII se otevírají jako ANSI.',
    'Počet znaků, které v cílovém kódování neexistují: %s (%s; první je na řádku %s). Byly by nahraz' +
      'eny podobným písmenem nebo znakem "?".',
    'Počet neplatných částí souboru: %s (kódování %s; první je na řádku %s). Byly by nahrazeny náhra' +
      'dním znakem.',
    'Soubor zatím nebyl změněn. Přesto jej nahradit?',
    'Převod zrušen. Soubor nebyl změněn.',
    'Znak "%s" v kódování tohoto souboru (%s) neexistuje. Nic nebylo uloženo. Chcete-li jej použít, ' +
      'nejprve převeďte soubor na UTF-8: %s.',
    'Soubor je zobrazen jako %s, ale jeho kódování je %s. Uložení by jej poškodilo. Vyberte správné ' +
      'kódování v seznamu zobrazení a upravte znovu.',
    'Japonské',
    'Čínské zjednodušené',
    'Korejské',
    'Čínské tradiční',
    'NOVÉ AKTUALIZACE',
    'Nové soubory: výchozí kódování a konec řádku se nyní použijí. K dispozici je i UTF-16, regionál' +
      'ní znakové sady a ANSI.',
    'Převod kódování nebo konců řádků ukazuje procenta, lze jej zrušit a varuje před ztrátou znaků.',
    'Znak, který kódování souboru nemá, se už neukládá jako "?".',
    'FastMerge: legenda barev, porovnání podle klíče, pravidla sloupců, trojcestné sloučení, patch, ' +
      'export rozdílů a vrácení uložení.',
    'Poslední soubory: operace se souborem a chat s AI. Rozdělení a sloučení mají nové obrazovky.',
    'Hledání: jeden řádek pro každý výskyt a "Přejít na začátek". Filtr funguje i při okamžitém otev' +
      'ření.',
    'Hlavní panel lze přizpůsobit. Z jednoho upraveného řádku jich může být několik.');

  cJapanese: array[0..20] of string = (
    'ASCII のみの既存ファイルにも使用(&A)',
    'ASCII のみのファイルは %s として開きます。',
    'ASCII のみのファイルは ANSI として開きます。',
    '%s 文字が %s に存在しません（最初は %s 行目）。似た文字または「?」に置き換えられます。',
    '%s か所が %s として無効です（最初は %s 行目）。代替文字に置き換えられます。',
    'ファイルはまだ変更されていません。それでも置き換えますか？',
    '変換をキャンセルしました。ファイルは変更されていません。',
    '文字「%s」はこのファイルのエンコード (%s) に存在しません。何も保存されていません。使用するには、先にファイルを UTF-8 に変換してください: %s。',
    'ファイルは %s として表示されていますが、実際のエンコードは %s です。保存するとファイルが壊れます。表示リストで正しいエンコードを選んでから編集してください。',
    '日本語',
    '簡体字中国語',
    '韓国語',
    '繁体字中国語',
    '最近の更新',
    '新規ファイル：既定のエンコードと改行コードが正しく適用されます。UTF-16、地域別文字セット、ANSI も選べます。',
    'エンコードや改行コードの変換は進捗率を表示し、キャンセルでき、文字が失われる前に警告します。',
    'ファイルのエンコードにない文字が「?」として保存されることはなくなりました。',
    'FastMerge：色の凡例、キーによる比較、列ルール、3 方向マージ、パッチ、差分のみのエクスポート、保存の取り消し。',
    '最近使ったファイル：ファイル操作と AI チャット。分割と結合の画面を一新しました。',
    '検索：一致ごとに 1 行を表示し、「先頭へ移動」を追加。フィルターは即時オープンでも使えます。',
    'メインツールバーをカスタマイズできます。1 行の編集を複数行にできます。');

  cChineseSimplified: array[0..20] of string = (
    '也用于仅含 ASCII 的现有文件(&A)',
    '仅含 ASCII 的文件现在以 %s 打开。',
    '仅含 ASCII 的文件以 ANSI 打开。',
    '有 %s 个字符在 %s 中不存在（第一个在第 %s 行）。它们将被替换为相近的字母或“?”。',
    '文件中有 %s 处在 %s 中无效（第一处在第 %s 行）。它们将被替换为替代字符。',
    '文件尚未更改。仍要替换吗？',
    '转换已取消。文件未更改。',
    '字符“%s”在此文件的编码 (%s) 中不存在。未保存任何内容。若要使用它，请先将文件转换为 UTF-8：%s。',
    '文件当前以 %s 显示，但其编码为 %s。保存会损坏文件。请在视图列表中选择正确的编码，然后重新编辑。',
    '日文',
    '简体中文',
    '韩文',
    '繁体中文',
    '近期更新',
    '新文件：默认编码和换行符现在会真正生效。还可选择 UTF-16、区域字符集和 ANSI。',
    '转换编码或换行符时显示百分比，可以取消，并在丢失字符前发出警告。',
    '文件编码中没有的字符不再被保存为“?”。',
    'FastMerge：颜色图例、按键比较、列规则、三方合并、补丁、仅导出差异以及撤销保存。',
    '最近的文件：文件操作和 AI 对话。拆分与合并采用全新界面。',
    '查找：每个匹配项一行，并可“转到开头”。筛选在即时打开时也可用。',
    '主工具栏可自定义。编辑一行可以变成多行。');

  cChineseTraditional: array[0..20] of string = (
    '也用於僅含 ASCII 的現有檔案(&A)',
    '僅含 ASCII 的檔案現在以 %s 開啟。',
    '僅含 ASCII 的檔案以 ANSI 開啟。',
    '有 %s 個字元在 %s 中不存在（第一個在第 %s 行）。它們將被取代為相近的字母或「?」。',
    '檔案中有 %s 處在 %s 中無效（第一處在第 %s 行）。它們將被取代為替代字元。',
    '檔案尚未變更。仍要取代嗎？',
    '轉換已取消。檔案未變更。',
    '字元「%s」在此檔案的編碼 (%s) 中不存在。未儲存任何內容。若要使用它，請先將檔案轉換為 UTF-8：%s。',
    '檔案目前以 %s 顯示，但其編碼為 %s。儲存會損壞檔案。請在檢視清單中選擇正確的編碼，然後重新編輯。',
    '日文',
    '簡體中文',
    '韓文',
    '繁體中文',
    '近期更新',
    '新檔案：預設編碼和換行符現在會真正生效。還可選擇 UTF-16、地區字元集和 ANSI。',
    '轉換編碼或換行符時顯示百分比，可以取消，並在遺失字元前發出警告。',
    '檔案編碼中沒有的字元不再被儲存為「?」。',
    'FastMerge：顏色圖例、依索引鍵比較、欄規則、三方合併、修補檔、僅匯出差異以及復原儲存。',
    '最近的檔案：檔案操作和 AI 對話。分割與合併採用全新畫面。',
    '尋找：每個相符項目一列，並可「移至開頭」。篩選在即時開啟時也可用。',
    '主工具列可自訂。編輯一行可以變成多行。');

  cArabic: array[0..20] of string = (
    'استخدامه أيضًا للملفات الموجودة التي تحتوي على ASCII فقط',
    'تُفتح الآن الملفات التي تحتوي على ASCII فقط بترميز %s.',
    'تُفتح الملفات التي تحتوي على ASCII فقط بترميز ANSI.',
    'عدد الأحرف غير الموجودة في الترميز المطلوب: %s (%s؛ أولها في السطر %s). ستُستبدل بحرف مشابه أو ' +
      'بالعلامة "?".',
    'عدد الأجزاء غير الصالحة في الملف: %s (الترميز %s؛ أولها في السطر %s). ستُستبدل بحرف بديل.',
    'لم يتغير الملف بعد. هل تريد استبداله على أي حال؟',
    'أُلغي التحويل. لم يتغير الملف.',
    'الحرف "%s" غير موجود في ترميز هذا الملف (%s). لم يُحفظ أي شيء. لاستخدامه، حوّل الملف أولًا إلى ' +
      'UTF-8: %s.',
    'يُعرض الملف بترميز %s، لكن ترميزه الفعلي هو %s. سيؤدي الحفظ إلى إتلافه. اختر الترميز الصحيح في ' +
      'قائمة العرض ثم حرّر من جديد.',
    'اليابانية',
    'الصينية المبسطة',
    'الكورية',
    'الصينية التقليدية',
    'التحديثات الأخيرة',
    'الملفات الجديدة: يُطبَّق الآن الترميز ونهاية السطر الافتراضيان. يتوفر أيضًا UTF-16 ومجموعات الأ' +
      'حرف الإقليمية وANSI.',
    'تحويل الترميز أو نهايات الأسطر يعرض النسبة المئوية، ويمكن إلغاؤه، وينبّه قبل فقدان أي أحرف.',
    'لم يعد الحرف غير الموجود في ترميز الملف يُحفظ على شكل "?".',
    'FastMerge: مفتاح الألوان، والمقارنة حسب المفتاح، وقواعد الأعمدة، والدمج الثلاثي، والتصحيحات، وت' +
      'صدير الاختلافات، والتراجع عن الحفظ.',
    'الملفات الأخيرة: عمليات على الملف ومحادثة مع الذكاء الاصطناعي. شاشات جديدة للتقسيم والدمج.',
    'البحث: صف لكل نتيجة و"الانتقال إلى البداية". يعمل عامل التصفية أيضًا مع الفتح الفوري.',
    'يمكن تخصيص الشريط الرئيسي. يمكن أن يصبح السطر المحرَّر عدة أسطر.');

  cHebrew: array[0..20] of string = (
    'להשתמש גם בקבצים קיימים עם ASCII בלבד',
    'קבצים עם ASCII בלבד נפתחים כעת בתור %s.',
    'קבצים עם ASCII בלבד נפתחים בתור ANSI.',
    'מספר התווים שאינם קיימים בקידוד היעד: %s (%s; הראשון בשורה %s). הם יוחלפו באות דומה או בסימן "?' +
      '".',
    'מספר החלקים הלא תקינים בקובץ: %s (קידוד %s; הראשון בשורה %s). הם יוחלפו בתו חלופי.',
    'הקובץ עדיין לא השתנה. להחליף אותו בכל זאת?',
    'ההמרה בוטלה. הקובץ לא השתנה.',
    'התו "%s" אינו קיים בקידוד של קובץ זה (%s). דבר לא נשמר. כדי להשתמש בו, יש להמיר תחילה את הקובץ ' +
      'ל-UTF-8: %s.',
    'הקובץ מוצג בתור %s, אך הקידוד שלו הוא %s. שמירה תפגום בו. יש לבחור את הקידוד הנכון ברשימת התצוג' +
      'ה ולערוך שוב.',
    'יפנית',
    'סינית מפושטת',
    'קוריאנית',
    'סינית מסורתית',
    'עדכונים אחרונים',
    'קבצים חדשים: קידוד ברירת המחדל וסוף השורה מוחלים כעת. זמינים גם UTF-16, ערכות תווים אזוריות ו-A' +
      'NSI.',
    'המרת קידוד או סופי שורה מציגה אחוזים, ניתנת לביטול ומזהירה לפני אובדן תווים.',
    'תו שאינו קיים בקידוד הקובץ אינו נשמר עוד כסימן "?".',
    'FastMerge: מקרא צבעים, השוואה לפי מפתח, כללי עמודות, מיזוג תלת-כיווני, טלאים, ייצוא ההבדלים ובי' +
      'טול שמירות.',
    'קבצים אחרונים: פעולות על הקובץ ושיחה עם AI. מסכים חדשים לפיצול ולמיזוג.',
    'חיפוש: שורה לכל מופע ו"מעבר להתחלה". המסנן פועל גם בפתיחה מיידית.',
    'ניתן להתאים אישית את הסרגל הראשי. שורה ערוכה אחת יכולה להפוך לכמה שורות.');

  cHindi: array[0..20] of string = (
    'केवल ASCII वाली मौजूदा फ़ाइलों के लिए भी उपयोग करें',
    'केवल ASCII वाली फ़ाइलें अब %s के रूप में खुलती हैं।',
    'केवल ASCII वाली फ़ाइलें ANSI के रूप में खुलती हैं।',
    '%s वर्ण %s में मौजूद नहीं हैं (पहला पंक्ति %s पर है)। उनकी जगह मिलता-जुलता अक्षर या "?" आ जाएगा' +
      '।',
    'फ़ाइल के %s भाग %s में मान्य नहीं हैं (पहला पंक्ति %s पर है)। उनकी जगह एक स्थानापन्न वर्ण आ जाए' +
      'गा।',
    'फ़ाइल अभी तक बदली नहीं गई है। फिर भी बदलें?',
    'रूपांतरण रद्द किया गया। फ़ाइल नहीं बदली गई।',
    'वर्ण "%s" इस फ़ाइल की एन्कोडिंग (%s) में मौजूद नहीं है। कुछ भी सहेजा नहीं गया। इसका उपयोग करने ' +
      'के लिए पहले फ़ाइल को UTF-8 में बदलें: %s।',
    'फ़ाइल %s के रूप में दिखाई जा रही है, लेकिन उसकी एन्कोडिंग %s है। सहेजने से वह खराब हो जाएगी। दृ' +
      'श्य सूची में सही एन्कोडिंग चुनें और फिर से संपादित करें।',
    'जापानी',
    'सरलीकृत चीनी',
    'कोरियाई',
    'पारंपरिक चीनी',
    'हाल के अपडेट',
    'नई फ़ाइलें: डिफ़ॉल्ट एन्कोडिंग और पंक्ति-अंत अब लागू होते हैं। UTF-16, क्षेत्रीय वर्ण सेट और AN' +
      'SI भी उपलब्ध हैं।',
    'एन्कोडिंग या पंक्ति-अंत बदलते समय प्रतिशत दिखता है, उसे रद्द किया जा सकता है और वर्ण खोने से पह' +
      'ले चेतावनी मिलती है।',
    'जो वर्ण फ़ाइल की एन्कोडिंग में नहीं है, वह अब "?" के रूप में नहीं सहेजा जाता।',
    'FastMerge: रंग संकेत, कुंजी से तुलना, कॉलम नियम, तीन-तरफ़ा मर्ज, पैच, केवल अंतर का निर्यात और स' +
      'हेजना पूर्ववत करना।',
    'हाल की फ़ाइलें: फ़ाइल कार्य और AI चैट। विभाजन और मर्ज की नई स्क्रीन।',
    'खोज: हर मिलान के लिए एक पंक्ति और "शुरुआत पर जाएँ"। फ़िल्टर तुरंत खोलने पर भी काम करता है।',
    'मुख्य टूलबार अनुकूलित किया जा सकता है। एक संपादित पंक्ति कई पंक्तियाँ बन सकती है।');

  cRussian: array[0..20] of string = (
    'Использовать и для существующих файлов только с &ASCII',
    'Файлы только с ASCII теперь открываются как %s.',
    'Файлы только с ASCII открываются как ANSI.',
    'Символов, которых нет в целевой кодировке: %s (%s; первый в строке %s). Они будут заменены похо' +
      'жей буквой или знаком «?».',
    'Недопустимых фрагментов файла: %s (кодировка %s; первый в строке %s). Они будут заменены символ' +
      'ом-заменителем.',
    'Файл ещё не изменён. Всё равно заменить его?',
    'Преобразование отменено. Файл не изменён.',
    'Символа «%s» нет в кодировке этого файла (%s). Ничего не сохранено. Чтобы использовать его, сна' +
      'чала преобразуйте файл в UTF-8: %s.',
    'Файл показан как %s, но его кодировка — %s. Сохранение повредит файл. Выберите правильную кодир' +
      'овку в списке просмотра и повторите правку.',
    'Японский',
    'Китайский упрощённый',
    'Корейский',
    'Китайский традиционный',
    'НЕДАВНИЕ ОБНОВЛЕНИЯ',
    'Новые файлы: кодировка и конец строки по умолчанию теперь применяются. Доступны также UTF-16, р' +
      'егиональные наборы и ANSI.',
    'Преобразование кодировки или концов строк показывает процент, его можно отменить, и оно предупр' +
      'еждает о потере символов.',
    'Символ, которого нет в кодировке файла, больше не сохраняется как «?».',
    'FastMerge: легенда цветов, сравнение по ключу, правила столбцов, трёхстороннее слияние, патчи, ' +
      'экспорт различий и отмена сохранений.',
    'Недавние файлы: операции с файлом и чат с ИИ. Новые экраны разделения и объединения.',
    'Поиск: отдельная строка для каждого совпадения и «Перейти в начало». Фильтр работает и при мгно' +
      'венном открытии.',
    'Главную панель можно настроить. Одна изменённая строка может стать несколькими.');

  cKorean: array[0..20] of string = (
    'ASCII만 있는 기존 파일에도 사용(&A)',
    'ASCII만 있는 파일은 이제 %s(으)로 열립니다.',
    'ASCII만 있는 파일은 ANSI로 열립니다.',
    '문자 %s개가 %s에 없습니다(첫 번째는 %s번째 줄). 비슷한 글자나 "?"로 바뀝니다.',
    '파일의 %s곳이 %s에서 유효하지 않습니다(첫 번째는 %s번째 줄). 대체 문자로 바뀝니다.',
    '파일은 아직 변경되지 않았습니다. 그래도 바꾸시겠습니까?',
    '변환이 취소되었습니다. 파일은 변경되지 않았습니다.',
    '문자 "%s"은(는) 이 파일의 인코딩(%s)에 없습니다. 아무것도 저장되지 않았습니다. 사용하려면 먼저 파일을 UTF-8로 변환하세요: %s.',
    '파일이 %s(으)로 표시되고 있지만 실제 인코딩은 %s입니다. 저장하면 파일이 손상됩니다. 보기 목록에서 올바른 인코딩을 선택한 후 다시 편집하세요.',
    '일본어',
    '중국어 간체',
    '한국어',
    '중국어 번체',
    '최근 업데이트',
    '새 파일: 기본 인코딩과 줄 끝이 이제 제대로 적용됩니다. UTF-16, 지역 문자 집합, ANSI도 선택할 수 있습니다.',
    '인코딩이나 줄 끝 변환은 진행률을 표시하고 취소할 수 있으며 문자가 손실되기 전에 경고합니다.',
    '파일 인코딩에 없는 문자가 더 이상 "?"로 저장되지 않습니다.',
    'FastMerge: 색상 범례, 키 기준 비교, 열 규칙, 3방향 병합, 패치, 차이점만 내보내기, 저장 실행 취소.',
    '최근 파일: 파일 작업과 AI 채팅. 분할과 병합 화면이 새로워졌습니다.',
    '찾기: 일치 항목마다 한 행과 "처음으로 이동". 필터는 즉시 열기에서도 작동합니다.',
    '기본 도구 모음을 사용자 지정할 수 있습니다. 편집한 한 줄이 여러 줄이 될 수 있습니다.');

  cDutch: array[0..20] of string = (
    'Ook gebruiken voor bestaande bestanden met alleen &ASCII',
    'Bestanden met alleen ASCII worden nu geopend als %s.',
    'Bestanden met alleen ASCII worden geopend als ANSI.',
    '%s tekens bestaan niet in %s (het eerste staat op regel %s). Ze zouden worden vervangen door ee' +
      'n gelijkende letter of door "?".',
    '%s delen van het bestand zijn niet geldig in %s (het eerste staat op regel %s). Ze zouden worde' +
      'n vervangen door een vervangend teken.',
    'Het bestand is nog niet gewijzigd. Toch vervangen?',
    'Conversie geannuleerd. Het bestand is niet gewijzigd.',
    'Het teken "%s" bestaat niet in de codering van dit bestand (%s). Er is niets opgeslagen. Conver' +
      'teer het bestand eerst naar UTF-8 om het te gebruiken: %s.',
    'Het bestand wordt getoond als %s, maar de codering is %s. Opslaan zou het beschadigen. Kies de ' +
      'juiste codering in de weergavelijst en bewerk opnieuw.',
    'Japans',
    'Vereenvoudigd Chinees',
    'Koreaans',
    'Traditioneel Chinees',
    'RECENTE UPDATES',
    'Nieuwe bestanden: de standaardcodering en het standaardregeleinde worden nu toegepast. Ook UTF-' +
      '16, regionale tekensets en ANSI zijn beschikbaar.',
    'Het converteren van codering of regeleinden toont het percentage, is te annuleren en waarschuwt' +
      ' voordat tekens verloren gaan.',
    'Een teken dat niet in de codering van het bestand bestaat, wordt niet meer als "?" opgeslagen.',
    'FastMerge: kleurlegenda, vergelijken op sleutel, kolomregels, driewegsamenvoeging, patch, expor' +
      't van de verschillen en ongedaan maken van opslaan.',
    'Recente bestanden: bestandsbewerkingen en AI-chat. Splitsen en samenvoegen hebben nieuwe scherm' +
      'en.',
    'Zoeken: één rij per treffer en "Naar het begin". Het filter werkt ook bij direct openen.',
    'De hoofdwerkbalk is aan te passen. Eén bewerkte regel kan meerdere regels worden.');

  cTurkish: array[0..20] of string = (
    'Yalnızca &ASCII içeren mevcut dosyalarda da kullan',
    'Yalnızca ASCII içeren dosyalar artık %s olarak açılır.',
    'Yalnızca ASCII içeren dosyalar ANSI olarak açılır.',
    '%s karakter %s içinde yok (ilki %s. satırda). Benzer bir harfle veya "?" ile değiştirilirler.',
    'Dosyanın %s bölümü %s için geçersiz (ilki %s. satırda). Yerine geçen bir karakterle değiştirili' +
      'rler.',
    'Dosya henüz değiştirilmedi. Yine de değiştirilsin mi?',
    'Dönüştürme iptal edildi. Dosya değiştirilmedi.',
    '"%s" karakteri bu dosyanın kodlamasında (%s) yok. Hiçbir şey kaydedilmedi. Kullanmak için önce ' +
      'dosyayı UTF-8''e dönüştürün: %s.',
    'Dosya %s olarak gösteriliyor, ancak kodlaması %s. Kaydetmek dosyayı bozar. Görünüm listesinden ' +
      'doğru kodlamayı seçip yeniden düzenleyin.',
    'Japonca',
    'Basitleştirilmiş Çince',
    'Korece',
    'Geleneksel Çince',
    'SON GÜNCELLEMELER',
    'Yeni dosyalar: varsayılan kodlama ve satır sonu artık uygulanıyor. UTF-16, bölgesel karakter kü' +
      'meleri ve ANSI de seçilebilir.',
    'Kodlama veya satır sonu dönüştürme yüzdeyi gösterir, iptal edilebilir ve karakter kaybından önc' +
      'e uyarır.',
    'Dosyanın kodlamasında olmayan bir karakter artık "?" olarak kaydedilmez.',
    'FastMerge: renk açıklaması, anahtara göre karşılaştırma, sütun kuralları, üç yönlü birleştirme,' +
      ' yama, farkları dışa aktarma ve kaydetmeyi geri alma.',
    'Son dosyalar: dosya işlemleri ve yapay zekâ sohbeti. Bölme ve birleştirme ekranları yenilendi.',
    'Bul: her eşleşme için bir satır ve "Başa git". Filtre anında açmada da çalışır.',
    'Ana araç çubuğu özelleştirilebilir. Düzenlenen bir satır birden çok satıra dönüşebilir.');

  cUkrainian: array[0..20] of string = (
    'Використовувати й для наявних файлів лише з &ASCII',
    'Файли лише з ASCII тепер відкриваються як %s.',
    'Файли лише з ASCII відкриваються як ANSI.',
    'Символів, яких немає в цільовому кодуванні: %s (%s; перший у рядку %s). Їх буде замінено схожою' +
      ' літерою або знаком «?».',
    'Неприпустимих фрагментів файлу: %s (кодування %s; перший у рядку %s). Їх буде замінено символом' +
      '-замінником.',
    'Файл ще не змінено. Усе одно замінити його?',
    'Перетворення скасовано. Файл не змінено.',
    'Символу «%s» немає в кодуванні цього файлу (%s). Нічого не збережено. Щоб використати його, спо' +
      'чатку перетворіть файл на UTF-8: %s.',
    'Файл показано як %s, але його кодування — %s. Збереження пошкодить файл. Виберіть правильне код' +
      'ування у списку перегляду й відредагуйте знову.',
    'Японська',
    'Китайська спрощена',
    'Корейська',
    'Китайська традиційна',
    'ОСТАННІ ОНОВЛЕННЯ',
    'Нові файли: типове кодування та кінець рядка тепер застосовуються. Доступні також UTF-16, регіо' +
      'нальні набори та ANSI.',
    'Перетворення кодування або кінців рядків показує відсоток, його можна скасувати, і воно поперед' +
      'жає про втрату символів.',
    'Символ, якого немає в кодуванні файлу, більше не зберігається як «?».',
    'FastMerge: легенда кольорів, порівняння за ключем, правила стовпців, тристороннє злиття, патчі,' +
      ' експорт відмінностей і скасування збережень.',
    'Останні файли: операції з файлом і чат зі ШІ. Нові екрани поділу та об’єднання.',
    'Пошук: окремий рядок для кожного збігу та «Перейти на початок». Фільтр працює й під час миттєво' +
      'го відкриття.',
    'Головну панель можна налаштувати. Один змінений рядок може стати кількома.');

  cThai: array[0..20] of string = (
    'ใช้กับไฟล์ที่มีอยู่ซึ่งมีเฉพาะ ASCII ด้วย',
    'ไฟล์ที่มีเฉพาะ ASCII จะเปิดเป็น %s',
    'ไฟล์ที่มีเฉพาะ ASCII จะเปิดเป็น ANSI',
    'มีอักขระ %s ตัวที่ไม่มีใน %s (ตัวแรกอยู่ที่บรรทัด %s) อักขระเหล่านี้จะถูกแทนที่ด้วยตัวอักษรที่ค' +
      'ล้ายกันหรือ "?"',
    'มี %s ส่วนของไฟล์ที่ไม่ถูกต้องใน %s (ส่วนแรกอยู่ที่บรรทัด %s) ส่วนเหล่านี้จะถูกแทนที่ด้วยอักขระ' +
      'ทดแทน',
    'ไฟล์ยังไม่ถูกเปลี่ยนแปลง ต้องการแทนที่ต่อไปหรือไม่',
    'ยกเลิกการแปลงแล้ว ไฟล์ไม่ถูกเปลี่ยนแปลง',
    'อักขระ "%s" ไม่มีในการเข้ารหัสของไฟล์นี้ (%s) ไม่มีการบันทึกใด ๆ หากต้องการใช้ ให้แปลงไฟล์เป็น ' +
      'UTF-8 ก่อน: %s',
    'ไฟล์แสดงเป็น %s แต่การเข้ารหัสจริงคือ %s การบันทึกจะทำให้ไฟล์เสียหาย เลือกการเข้ารหัสที่ถูกต้อง' +
      'ในรายการมุมมองแล้วแก้ไขอีกครั้ง',
    'ญี่ปุ่น',
    'จีนตัวย่อ',
    'เกาหลี',
    'จีนตัวเต็ม',
    'อัปเดตล่าสุด',
    'ไฟล์ใหม่: การเข้ารหัสและการขึ้นบรรทัดเริ่มต้นถูกนำไปใช้จริงแล้ว มี UTF-16 ชุดอักขระตามภูมิภาค แ' +
      'ละ ANSI ให้เลือกด้วย',
    'การแปลงการเข้ารหัสหรือการขึ้นบรรทัดแสดงเปอร์เซ็นต์ ยกเลิกได้ และเตือนก่อนที่อักขระจะสูญหาย',
    'อักขระที่ไม่มีในการเข้ารหัสของไฟล์จะไม่ถูกบันทึกเป็น "?" อีกต่อไป',
    'FastMerge: คำอธิบายสี เปรียบเทียบตามคีย์ กฎคอลัมน์ ผสานสามทาง แพตช์ ส่งออกเฉพาะความแตกต่าง และเ' +
      'ลิกทำการบันทึก',
    'ไฟล์ล่าสุด: การดำเนินการกับไฟล์และแชตกับ AI หน้าจอแบ่งและผสานแบบใหม่',
    'ค้นหา: หนึ่งแถวต่อหนึ่งรายการที่พบ และ "ไปที่จุดเริ่มต้น" ตัวกรองใช้ได้กับการเปิดทันทีด้วย',
    'ปรับแต่งแถบเครื่องมือหลักได้ บรรทัดเดียวที่แก้ไขสามารถกลายเป็นหลายบรรทัด');

  cGreek: array[0..20] of string = (
    'Χρήση και για υπάρχοντα αρχεία μόνο με &ASCII',
    'Τα αρχεία μόνο με ASCII ανοίγουν πλέον ως %s.',
    'Τα αρχεία μόνο με ASCII ανοίγουν ως ANSI.',
    '%s χαρακτήρες δεν υπάρχουν στο %s (ο πρώτος είναι στη γραμμή %s). Θα αντικατασταθούν από παρόμο' +
      'ιο γράμμα ή από "?".',
    '%s τμήματα του αρχείου δεν είναι έγκυρα στο %s (το πρώτο είναι στη γραμμή %s). Θα αντικατασταθο' +
      'ύν από έναν χαρακτήρα υποκατάστασης.',
    'Το αρχείο δεν έχει αλλάξει ακόμη. Να αντικατασταθεί ούτως ή άλλως;',
    'Η μετατροπή ακυρώθηκε. Το αρχείο δεν άλλαξε.',
    'Ο χαρακτήρας "%s" δεν υπάρχει στην κωδικοποίηση αυτού του αρχείου (%s). Δεν αποθηκεύτηκε τίποτα' +
      '. Για να τον χρησιμοποιήσετε, μετατρέψτε πρώτα το αρχείο σε UTF-8: %s.',
    'Το αρχείο εμφανίζεται ως %s, αλλά η κωδικοποίησή του είναι %s. Η αποθήκευση θα το κατέστρεφε. Ε' +
      'πιλέξτε τη σωστή κωδικοποίηση στη λίστα προβολής και επεξεργαστείτε ξανά.',
    'Ιαπωνικά',
    'Απλοποιημένα κινεζικά',
    'Κορεατικά',
    'Παραδοσιακά κινεζικά',
    'ΠΡΟΣΦΑΤΕΣ ΕΝΗΜΕΡΩΣΕΙΣ',
    'Νέα αρχεία: η προεπιλεγμένη κωδικοποίηση και το τέλος γραμμής εφαρμόζονται πλέον. Διατίθενται ε' +
      'πίσης UTF-16, τοπικά σύνολα χαρακτήρων και ANSI.',
    'Η μετατροπή κωδικοποίησης ή τέλους γραμμής δείχνει το ποσοστό, ακυρώνεται και προειδοποιεί πριν' +
      ' χαθούν χαρακτήρες.',
    'Ένας χαρακτήρας που δεν υπάρχει στην κωδικοποίηση του αρχείου δεν αποθηκεύεται πλέον ως "?".',
    'FastMerge: υπόμνημα χρωμάτων, σύγκριση με κλειδί, κανόνες στηλών, τριπλή συγχώνευση, patch, εξα' +
      'γωγή των διαφορών και αναίρεση αποθηκεύσεων.',
    'Πρόσφατα αρχεία: ενέργειες στο αρχείο και συνομιλία με AI. Νέες οθόνες διαίρεσης και συγχώνευση' +
      'ς.',
    'Εύρεση: μία γραμμή για κάθε εμφάνιση και "Μετάβαση στην αρχή". Το φίλτρο λειτουργεί και στο άμε' +
      'σο άνοιγμα.',
    'Η κύρια γραμμή εργαλείων προσαρμόζεται. Μία γραμμή που επεξεργάζεστε μπορεί να γίνει πολλές.');

  cNorwegian: array[0..20] of string = (
    'Bruk den også for eksisterende filer med bare &ASCII',
    'Filer med bare ASCII åpnes nå som %s.',
    'Filer med bare ASCII åpnes som ANSI.',
    '%s tegn finnes ikke i %s (det første er på linje %s). De ville bli erstattet av en lignende bok' +
      'stav eller av "?".',
    '%s deler av filen er ikke gyldige i %s (den første er på linje %s). De ville bli erstattet av e' +
      't erstatningstegn.',
    'Filen er ikke endret ennå. Vil du erstatte den likevel?',
    'Konverteringen ble avbrutt. Filen ble ikke endret.',
    'Tegnet "%s" finnes ikke i kodingen til denne filen (%s). Ingenting ble lagret. Konverter filen ' +
      'til UTF-8 først for å bruke det: %s.',
    'Filen vises som %s, men kodingen er %s. Lagring ville skade den. Velg riktig koding i visningsl' +
      'isten og rediger på nytt.',
    'Japansk',
    'Forenklet kinesisk',
    'Koreansk',
    'Tradisjonell kinesisk',
    'NYLIGE OPPDATERINGER',
    'Nye filer: standardkoding og standard linjeslutt blir nå brukt. UTF-16, regionale tegnsett og A' +
      'NSI kan også velges.',
    'Konvertering av koding eller linjeslutt viser prosent, kan avbrytes og advarer før tegn går tap' +
      't.',
    'Et tegn som ikke finnes i filens koding, lagres ikke lenger som "?".',
    'FastMerge: fargeforklaring, sammenligning etter nøkkel, kolonneregler, treveis fletting, patch,' +
      ' eksport av forskjellene og angring av lagringer.',
    'Nylige filer: filoperasjoner og AI-chat. Deling og fletting har nye skjermbilder.',
    'Søk: én rad for hvert treff og "Gå til begynnelsen". Filteret virker også ved umiddelbar åpning' +
      '.',
    'Hovedverktøylinjen kan tilpasses. Én redigert linje kan bli flere.');

  cSwedish: array[0..20] of string = (
    'Använd även för befintliga filer med bara &ASCII',
    'Filer med bara ASCII öppnas nu som %s.',
    'Filer med bara ASCII öppnas som ANSI.',
    '%s tecken finns inte i %s (det första är på rad %s). De skulle ersättas av en liknande bokstav ' +
      'eller av "?".',
    '%s delar av filen är inte giltiga i %s (den första är på rad %s). De skulle ersättas av ett ers' +
      'ättningstecken.',
    'Filen har inte ändrats än. Vill du ersätta den ändå?',
    'Konverteringen avbröts. Filen ändrades inte.',
    'Tecknet "%s" finns inte i filens kodning (%s). Inget sparades. Konvertera filen till UTF-8 förs' +
      't om du vill använda det: %s.',
    'Filen visas som %s, men dess kodning är %s. Att spara skulle skada den. Välj rätt kodning i vis' +
      'ningslistan och redigera igen.',
    'Japanska',
    'Förenklad kinesiska',
    'Koreanska',
    'Traditionell kinesiska',
    'SENASTE UPPDATERINGAR',
    'Nya filer: standardkodningen och standardradslutet används nu. UTF-16, regionala teckenuppsättn' +
      'ingar och ANSI kan också väljas.',
    'Konvertering av kodning eller radslut visar procent, kan avbrytas och varnar innan tecken går f' +
      'örlorade.',
    'Ett tecken som inte finns i filens kodning sparas inte längre som "?".',
    'FastMerge: färgförklaring, jämförelse efter nyckel, kolumnregler, trevägssammanfogning, patch, ' +
      'export av skillnaderna och ångra sparningar.',
    'Senaste filer: filåtgärder och AI-chatt. Dela och sammanfoga har nya vyer.',
    'Sök: en rad för varje träff och "Gå till början". Filtret fungerar även vid direktöppning.',
    'Huvudverktygsfältet kan anpassas. En redigerad rad kan bli flera.');

  cDanish: array[0..20] of string = (
    'Brug den også til eksisterende filer med kun &ASCII',
    'Filer med kun ASCII åbnes nu som %s.',
    'Filer med kun ASCII åbnes som ANSI.',
    '%s tegn findes ikke i %s (det første er på linje %s). De ville blive erstattet af et lignende b' +
      'ogstav eller af "?".',
    '%s dele af filen er ikke gyldige i %s (den første er på linje %s). De ville blive erstattet af ' +
      'et erstatningstegn.',
    'Filen er endnu ikke ændret. Vil du erstatte den alligevel?',
    'Konverteringen blev annulleret. Filen blev ikke ændret.',
    'Tegnet "%s" findes ikke i denne fils kodning (%s). Intet blev gemt. Konvertér først filen til U' +
      'TF-8 for at bruge det: %s.',
    'Filen vises som %s, men dens kodning er %s. Hvis du gemmer, bliver den beskadiget. Vælg den rig' +
      'tige kodning på visningslisten, og redigér igen.',
    'Japansk',
    'Forenklet kinesisk',
    'Koreansk',
    'Traditionelt kinesisk',
    'SENESTE OPDATERINGER',
    'Nye filer: standardkodningen og standardlinjeslutningen bliver nu brugt. UTF-16, regionale tegn' +
      'sæt og ANSI kan også vælges.',
    'Konvertering af kodning eller linjeslutninger viser procent, kan annulleres og advarer, før teg' +
      'n går tabt.',
    'Et tegn, som ikke findes i filens kodning, gemmes ikke længere som "?".',
    'FastMerge: farveforklaring, sammenligning efter nøgle, kolonneregler, trevejsfletning, patch, e' +
      'ksport af forskellene og fortrydelse af gemte ændringer.',
    'Seneste filer: filhandlinger og AI-chat. Opdeling og fletning har nye skærmbilleder.',
    'Søg: én række for hvert fund og "Gå til begyndelsen". Filteret virker også ved øjeblikkelig åbn' +
      'ing.',
    'Hovedværktøjslinjen kan tilpasses. Én redigeret linje kan blive til flere.');

  cIcelandic: array[0..20] of string = (
    'Nota einnig fyrir skrár sem fyrir eru og innihalda aðeins &ASCII',
    'Skrár með aðeins ASCII opnast nú sem %s.',
    'Skrár með aðeins ASCII opnast sem ANSI.',
    '%s stafir eru ekki til í %s (sá fyrsti er í línu %s). Svipaður bókstafur eða "?" kæmi í þeirra ' +
      'stað.',
    '%s hlutar skrárinnar eru ógildir í %s (sá fyrsti er í línu %s). Staðgengilstákn kæmi í þeirra s' +
      'tað.',
    'Skránni hefur ekki verið breytt enn. Skipta henni út samt?',
    'Hætt var við umbreytingu. Skránni var ekki breytt.',
    'Stafurinn "%s" er ekki til í kóðun þessarar skrár (%s). Ekkert var vistað. Til að nota hann þar' +
      'f fyrst að umbreyta skránni í UTF-8: %s.',
    'Skráin er sýnd sem %s en kóðun hennar er %s. Vistun myndi skemma hana. Veldu rétta kóðun í skoð' +
      'unarlistanum og breyttu aftur.',
    'Japanska',
    'Einfölduð kínverska',
    'Kóreska',
    'Hefðbundin kínverska',
    'NÝLEGAR UPPFÆRSLUR',
    'Nýjar skrár: sjálfgefin kóðun og línuendir eru nú notuð. UTF-16, svæðisbundin stafasett og ANSI' +
      ' eru líka í boði.',
    'Umbreyting kóðunar eða línuenda sýnir prósentu, hægt er að hætta við hana og hún varar við áður' +
      ' en stafir tapast.',
    'Stafur sem er ekki til í kóðun skrárinnar vistast ekki lengur sem "?".',
    'FastMerge: litaskýringar, samanburður eftir lykli, dálkareglur, þríhliða sameining, plástur, út' +
      'flutningur mismunar og afturköllun vistana.',
    'Nýlegar skrár: skráaraðgerðir og gervigreindarspjall. Skipting og sameining hafa nýja skjái.',
    'Leit: ein röð fyrir hvert tilvik og "Fara í byrjun". Sían virkar einnig við tafarlausa opnun.',
    'Hægt er að sérsníða aðalstikuna. Ein breytt lína getur orðið að mörgum.');

  cFinnish: array[0..20] of string = (
    'Käytä myös olemassa oleviin tiedostoihin, joissa on vain &ASCII-merkkejä',
    'Vain ASCII-merkkejä sisältävät tiedostot avataan nyt koodauksella %s.',
    'Vain ASCII-merkkejä sisältävät tiedostot avataan ANSI-koodauksella.',
    '%s merkkiä puuttuu koodauksesta %s (ensimmäinen on rivillä %s). Ne korvattaisiin samankaltaisel' +
      'la kirjaimella tai merkillä "?".',
    '%s kohtaa tiedostossa ei kelpaa koodauksessa %s (ensimmäinen on rivillä %s). Ne korvattaisiin k' +
      'orvausmerkillä.',
    'Tiedostoa ei ole vielä muutettu. Korvataanko se silti?',
    'Muunnos peruttiin. Tiedostoa ei muutettu.',
    'Merkkiä "%s" ei ole tämän tiedoston koodauksessa (%s). Mitään ei tallennettu. Jos haluat käyttä' +
      'ä sitä, muunna tiedosto ensin UTF-8-muotoon: %s.',
    'Tiedosto näytetään koodauksella %s, mutta sen koodaus on %s. Tallennus vahingoittaisi sitä. Val' +
      'itse oikea koodaus näkymäluettelosta ja muokkaa uudelleen.',
    'japani',
    'yksinkertaistettu kiina',
    'korea',
    'perinteinen kiina',
    'VIIMEISIMMÄT PÄIVITYKSET',
    'Uudet tiedostot: oletuskoodaus ja oletusrivinvaihto otetaan nyt käyttöön. Valittavana ovat myös' +
      ' UTF-16, alueelliset merkistöt ja ANSI.',
    'Koodauksen tai rivinvaihtojen muunnos näyttää prosentin, sen voi perua ja se varoittaa ennen me' +
      'rkkien katoamista.',
    'Merkkiä, jota tiedoston koodauksessa ei ole, ei enää tallenneta muodossa "?".',
    'FastMerge: värien selite, vertailu avaimen mukaan, sarakesäännöt, kolmisuuntainen yhdistäminen,' +
      ' patch, erojen vienti ja tallennusten kumoaminen.',
    'Viimeisimmät tiedostot: tiedostotoiminnot ja tekoälykeskustelu. Jakamisella ja yhdistämisellä o' +
      'n uudet näkymät.',
    'Etsi: oma rivi jokaiselle osumalle ja "Siirry alkuun". Suodatin toimii myös pika-avauksessa.',
    'Päätyökalupalkkia voi mukauttaa. Yhdestä muokatusta rivistä voi tulla useita.');

  cVietnamese: array[0..20] of string = (
    'Dùng cả cho các tệp hiện có chỉ chứa &ASCII',
    'Các tệp chỉ chứa ASCII nay được mở dưới dạng %s.',
    'Các tệp chỉ chứa ASCII được mở dưới dạng ANSI.',
    '%s ký tự không có trong %s (ký tự đầu tiên ở dòng %s). Chúng sẽ bị thay bằng chữ cái tương tự h' +
      'oặc "?".',
    '%s phần của tệp không hợp lệ trong %s (phần đầu tiên ở dòng %s). Chúng sẽ bị thay bằng ký tự th' +
      'ay thế.',
    'Tệp vẫn chưa bị thay đổi. Vẫn thay thế?',
    'Đã hủy chuyển đổi. Tệp không bị thay đổi.',
    'Ký tự "%s" không có trong bảng mã của tệp này (%s). Chưa có gì được lưu. Để dùng ký tự này, trư' +
      'ớc tiên hãy chuyển tệp sang UTF-8: %s.',
    'Tệp đang được hiển thị dưới dạng %s, nhưng bảng mã của nó là %s. Lưu sẽ làm hỏng tệp. Hãy chọn ' +
      'đúng bảng mã trong danh sách hiển thị rồi sửa lại.',
    'Nhật',
    'Trung giản thể',
    'Hàn',
    'Trung phồn thể',
    'CẬP NHẬT GẦN ĐÂY',
    'Tệp mới: bảng mã và ký tự xuống dòng mặc định nay được áp dụng. Ngoài ra còn có UTF-16, các bộ ' +
      'ký tự khu vực và ANSI.',
    'Chuyển đổi bảng mã hoặc ký tự xuống dòng hiển thị phần trăm, có thể hủy và cảnh báo trước khi m' +
      'ất ký tự.',
    'Ký tự không có trong bảng mã của tệp không còn bị lưu thành "?".',
    'FastMerge: chú giải màu, so sánh theo khóa, quy tắc cột, hợp nhất ba chiều, bản vá, xuất các kh' +
      'ác biệt và hoàn tác lần lưu.',
    'Tệp gần đây: thao tác với tệp và trò chuyện với AI. Màn hình tách và gộp mới.',
    'Tìm: mỗi kết quả một hàng và "Về đầu tệp". Bộ lọc cũng hoạt động khi mở tức thì.',
    'Có thể tùy chỉnh thanh công cụ chính. Một dòng được sửa có thể thành nhiều dòng.');

procedure AddFileFormatTexts(const APut: TFFmtPut);

  procedure Put(ALang: TAppLanguage; const ATexts: array of string);
  var
    I, B: Integer;
    H: string;
  begin
    for I := 0 to High(cFFmtKeys) do APut(ALang, cFFmtKeys[I], ATexts[I]);
    B := Length(cFFmtKeys);
    H := ATexts[B] + cHelpVersions + #13#10 + StringOfChar('-', 63);
    for I := 1 to cHelpItems do H := H + #13#10'  ' + ATexts[B + I];
    APut(ALang, cHelpKey, H + #13#10);
  end;

begin
  Put(alEnglish, cEnglish);
  Put(alPortuguese, cPortuguese);
  Put(alSpanish, cSpanish);
  Put(alFrench, cFrench);
  Put(alGerman, cGerman);
  Put(alItalian, cItalian);
  Put(alPolish, cPolish);
  Put(alPortuguesePT, cPortuguesePT);
  Put(alRomanian, cRomanian);
  Put(alHungarian, cHungarian);
  Put(alCzech, cCzech);
  Put(alJapanese, cJapanese);
  Put(alChineseSimplified, cChineseSimplified);
  Put(alChineseTraditional, cChineseTraditional);
  Put(alArabic, cArabic);
  Put(alHebrew, cHebrew);
  Put(alHindi, cHindi);
  Put(alRussian, cRussian);
  Put(alKorean, cKorean);
  Put(alDutch, cDutch);
  Put(alTurkish, cTurkish);
  Put(alUkrainian, cUkrainian);
  Put(alThai, cThai);
  Put(alGreek, cGreek);
  Put(alNorwegian, cNorwegian);
  Put(alSwedish, cSwedish);
  Put(alDanish, cDanish);
  Put(alIcelandic, cIcelandic);
  Put(alFinnish, cFinnish);
  Put(alVietnamese, cVietnamese);
end;

end.
