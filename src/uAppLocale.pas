unit uAppLocale;

{ Regional formats for the FastFile UI (dates, times, number grouping, currency).

  Modes:
    almFollowWindows   — keep the process FormatSettings from the OS (default;
                         safest against regressions on line # / date edits).
    almFollowUILanguage — apply the profile of GetCurrentLanguage.
    almCustom          — ShortDateFormat (+ derived separators) from prefs.

  Persistence / machine formats stay invariant (yyyy-mm-dd journal, SQL '.',
  filenames yyyymmdd_hhnnss). Only SysUtils.FormatSettings is updated for UI. }

interface

uses
  SysUtils, uI18n;

type
  TAppLocaleMode = (almFollowWindows, almFollowUILanguage, almCustom);

  TAppLocaleProfile = record
    ShortDateFormat: string;
    LongDateFormat: string;
    ShortTimeFormat: string;
    LongTimeFormat: string;
    DateSeparator: Char;
    TimeSeparator: Char;
    DecimalSeparator: Char;
    ThousandSeparator: Char;
    CurrencyString: string;
  end;

function AppLocaleModeToStr(AMode: TAppLocaleMode): string;
function AppLocaleModeFromStr(const S: string): TAppLocaleMode;

function DefaultLocaleProfileForLanguage(ALang: TAppLanguage): TAppLocaleProfile;
function WindowsLocaleProfile: TAppLocaleProfile;
function CustomLocaleProfile(const AShortDateFormat: string): TAppLocaleProfile;

function AppFormatSettings: TFormatSettings;
procedure ApplyAppLocale;
procedure ApplyAppLocaleFromPrefs(AMode: TAppLocaleMode;
  const ACustomShortDateFormat: string);

{ Display helpers — always use AppFormatSettings (after ApplyAppLocale). }
function AppFormatDate(const ADate: TDateTime): string;
function AppFormatDateTime(const ADateTime: TDateTime): string;
function AppFormatTime(const ATime: TDateTime): string;
function AppFormatIntGrouped(const AValue: Int64): string;

{ Invariant stamps for journals / logs / temp names — never locale-dependent. }
function AppInvariantDateTimeStamp(const ADateTime: TDateTime): string;
function AppInvariantFileStamp(const ADateTime: TDateTime): string;

const
  { Allowed Custom date patterns (UI combo). }
  cAppLocaleDatePatterns: array[0..4] of string = (
    'dd/mm/yyyy',
    'mm/dd/yyyy',
    'yyyy-mm-dd',
    'dd.mm.yyyy',
    'yyyy/mm/dd');

implementation

uses
  Windows;

var
  GAppFS: TFormatSettings;
  GAppFSReady: Boolean = False;
  GWindowsFSSnapshot: TFormatSettings;
  GWindowsFSCaptured: Boolean = False;

procedure CaptureWindowsFS;
begin
  if GWindowsFSCaptured then Exit;
  GWindowsFSSnapshot := FormatSettings;
  GWindowsFSCaptured := True;
end;

function AppLocaleModeToStr(AMode: TAppLocaleMode): string;
begin
  case AMode of
    almFollowUILanguage: Result := 'ui';
    almCustom: Result := 'custom';
  else
    Result := 'windows';
  end;
end;

function AppLocaleModeFromStr(const S: string): TAppLocaleMode;
var
  T: string;
begin
  T := LowerCase(Trim(S));
  if (T = 'ui') or (T = 'language') or (T = '1') then
    Result := almFollowUILanguage
  else if (T = 'custom') or (T = '2') then
    Result := almCustom
  else
    Result := almFollowWindows;
end;

procedure FillProfile(var P: TAppLocaleProfile;
  const AShortDate, ALongDate, AShortTime, ALongTime: string;
  ADateSep, ATimeSep, ADec, AThou: Char; const ACur: string);
begin
  P.ShortDateFormat := AShortDate;
  P.LongDateFormat := ALongDate;
  P.ShortTimeFormat := AShortTime;
  P.LongTimeFormat := ALongTime;
  P.DateSeparator := ADateSep;
  P.TimeSeparator := ATimeSep;
  P.DecimalSeparator := ADec;
  P.ThousandSeparator := AThou;
  P.CurrencyString := ACur;
end;

function DefaultLocaleProfileForLanguage(ALang: TAppLanguage): TAppLocaleProfile;
begin
  { Sensible defaults per UI language. Not every regional variant is split
    (e.g. alEnglish → en-US). Users who need OS rules use FollowWindows. }
  case ALang of
    alPortuguese, alPortuguesePT, alSpanish, alItalian, alFrench, alDutch,
    alRomanian, alTurkish, alGreek, alVietnamese:
      FillProfile(Result, 'dd/mm/yyyy', 'dddd, d mmmm yyyy', 'hh:nn', 'hh:nn:ss',
        '/', ':', ',', '.', '€');
    alGerman, alPolish, alCzech, alHungarian, alFinnish, alUkrainian, alRussian:
      FillProfile(Result, 'dd.mm.yyyy', 'dddd, d. mmmm yyyy', 'hh:nn', 'hh:nn:ss',
        '.', ':', ',', '.', '€');
    alNorwegian, alSwedish, alDanish, alIcelandic:
      FillProfile(Result, 'dd.mm.yyyy', 'dddd d. mmmm yyyy', 'hh:nn', 'hh:nn:ss',
        '.', ':', ',', ' ', 'kr');
    alEnglish:
      FillProfile(Result, 'mm/dd/yyyy', 'dddd, mmmm d, yyyy', 'h:nn ampm', 'h:nn:ss ampm',
        '/', ':', '.', ',', '$');
    alJapanese:
      FillProfile(Result, 'yyyy/mm/dd', 'yyyy"年"m"月"d"日"', 'hh:nn', 'hh:nn:ss',
        '/', ':', '.', ',', '¥');
    alChineseSimplified, alChineseTraditional:
      FillProfile(Result, 'yyyy/mm/dd', 'yyyy"年"m"月"d"日"', 'hh:nn', 'hh:nn:ss',
        '/', ':', '.', ',', '¥');
    alKorean:
      FillProfile(Result, 'yyyy-mm-dd', 'yyyy"년" m"월" d"일"', 'hh:nn', 'hh:nn:ss',
        '-', ':', '.', ',', '₩');
    alThai:
      FillProfile(Result, 'dd/mm/yyyy', 'd mmmm yyyy', 'hh:nn', 'hh:nn:ss',
        '/', ':', '.', ',', '฿');
    alHindi:
      FillProfile(Result, 'dd/mm/yyyy', 'd mmmm yyyy', 'hh:nn', 'hh:nn:ss',
        '/', ':', '.', ',', '₹');
    alArabic:
      FillProfile(Result, 'dd/mm/yyyy', 'dd mmmm yyyy', 'hh:nn', 'hh:nn:ss',
        '/', ':', '.', ',', 'ر.س.');
    alHebrew:
      FillProfile(Result, 'dd/mm/yyyy', 'dd mmmm yyyy', 'hh:nn', 'hh:nn:ss',
        '/', ':', '.', ',', '₪');
  else
    FillProfile(Result, 'yyyy-mm-dd', 'yyyy-mm-dd', 'hh:nn', 'hh:nn:ss',
      '-', ':', '.', ',', '');
  end;
  { Currency symbol refinements for non-euro Romance / others. }
  case ALang of
    alPortuguese: Result.CurrencyString := 'R$';
    alPortuguesePT: Result.CurrencyString := '€';
    alSpanish: Result.CurrencyString := '€';
    alFrench: Result.CurrencyString := '€';
    alDutch: Result.CurrencyString := '€';
    alTurkish: Result.CurrencyString := '₺';
    alRussian, alUkrainian: Result.CurrencyString := '₽';
    alPolish: Result.CurrencyString := 'zł';
    alCzech: Result.CurrencyString := 'Kč';
    alHungarian: Result.CurrencyString := 'Ft';
    alVietnamese: Result.CurrencyString := '₫';
  end;
end;

function WindowsLocaleProfile: TAppLocaleProfile;
begin
  CaptureWindowsFS;
  Result.ShortDateFormat := GWindowsFSSnapshot.ShortDateFormat;
  Result.LongDateFormat := GWindowsFSSnapshot.LongDateFormat;
  Result.ShortTimeFormat := GWindowsFSSnapshot.ShortTimeFormat;
  Result.LongTimeFormat := GWindowsFSSnapshot.LongTimeFormat;
  Result.DateSeparator := GWindowsFSSnapshot.DateSeparator;
  Result.TimeSeparator := GWindowsFSSnapshot.TimeSeparator;
  Result.DecimalSeparator := GWindowsFSSnapshot.DecimalSeparator;
  Result.ThousandSeparator := GWindowsFSSnapshot.ThousandSeparator;
  Result.CurrencyString := GWindowsFSSnapshot.CurrencyString;
end;

function InferDateSeparator(const AFmt: string): Char;
var
  i: Integer;
begin
  Result := '/';
  for i := 1 to Length(AFmt) do
    if CharInSet(AFmt[i], ['/', '-', '.']) then
      Exit(AFmt[i]);
end;

function CustomLocaleProfile(const AShortDateFormat: string): TAppLocaleProfile;
var
  Fmt: string;
  Base: TAppLocaleProfile;
  i: Integer;
  Ok: Boolean;
begin
  Fmt := Trim(AShortDateFormat);
  Ok := False;
  for i := Low(cAppLocaleDatePatterns) to High(cAppLocaleDatePatterns) do
    if SameText(Fmt, cAppLocaleDatePatterns[i]) then
    begin
      Ok := True;
      Break;
    end;
  if not Ok then
    Fmt := cAppLocaleDatePatterns[0];
  { Keep number/currency from the UI-language profile; only override date order. }
  Base := DefaultLocaleProfileForLanguage(GetCurrentLanguage);
  Result := Base;
  Result.ShortDateFormat := Fmt;
  Result.DateSeparator := InferDateSeparator(Fmt);
  if Pos('yyyy', LowerCase(Fmt)) > 0 then
    Result.LongDateFormat := Fmt;
end;

procedure ApplyProfile(const P: TAppLocaleProfile);
begin
  CaptureWindowsFS;
  GAppFS := GWindowsFSSnapshot;
  GAppFS.ShortDateFormat := P.ShortDateFormat;
  GAppFS.LongDateFormat := P.LongDateFormat;
  GAppFS.ShortTimeFormat := P.ShortTimeFormat;
  GAppFS.LongTimeFormat := P.LongTimeFormat;
  GAppFS.DateSeparator := P.DateSeparator;
  GAppFS.TimeSeparator := P.TimeSeparator;
  GAppFS.DecimalSeparator := P.DecimalSeparator;
  GAppFS.ThousandSeparator := P.ThousandSeparator;
  if P.ThousandSeparator = P.DecimalSeparator then
  begin
    if P.DecimalSeparator = ',' then
      GAppFS.ThousandSeparator := '.'
    else
      GAppFS.ThousandSeparator := ',';
  end;
  GAppFS.CurrencyString := P.CurrencyString;
  FormatSettings := GAppFS;
  GAppFSReady := True;
end;

procedure ApplyAppLocaleFromPrefs(AMode: TAppLocaleMode;
  const ACustomShortDateFormat: string);
begin
  case AMode of
    almFollowUILanguage:
      ApplyProfile(DefaultLocaleProfileForLanguage(GetCurrentLanguage));
    almCustom:
      ApplyProfile(CustomLocaleProfile(ACustomShortDateFormat));
  else
    ApplyProfile(WindowsLocaleProfile);
  end;
end;

procedure ApplyAppLocale;
begin
  { Lazy: prefs unit calls ApplyAppLocaleFromPrefs with stored values.
    This entry uses Windows until prefs wire it (avoids circular init). }
  if not GAppFSReady then
    ApplyProfile(WindowsLocaleProfile);
end;

function AppFormatSettings: TFormatSettings;
begin
  if not GAppFSReady then
    ApplyAppLocale;
  Result := GAppFS;
end;

function AppFormatDate(const ADate: TDateTime): string;
begin
  Result := DateToStr(ADate, AppFormatSettings);
end;

function AppFormatDateTime(const ADateTime: TDateTime): string;
begin
  Result := DateTimeToStr(ADateTime, AppFormatSettings);
end;

function AppFormatTime(const ATime: TDateTime): string;
begin
  Result := TimeToStr(ATime, AppFormatSettings);
end;

function AppFormatIntGrouped(const AValue: Int64): string;
begin
  Result := FormatFloat('#,##0', AValue, AppFormatSettings);
end;

function AppInvariantDateTimeStamp(const ADateTime: TDateTime): string;
begin
  Result := FormatDateTime('yyyy-mm-dd hh:nn:ss', ADateTime);
end;

function AppInvariantFileStamp(const ADateTime: TDateTime): string;
begin
  Result := FormatDateTime('yyyymmdd_hhnnss', ADateTime);
end;

initialization
  CaptureWindowsFS;
  GAppFS := GWindowsFSSnapshot;
  GAppFSReady := True;

end.
