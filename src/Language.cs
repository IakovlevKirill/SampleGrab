using System;
using System.IO;
using System.Globalization;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;

internal static class Options {
    static readonly string FileName=Path.Combine(AppDomain.CurrentDomain.BaseDirectory,"preferences.ini");
    [DllImport("kernel32.dll",CharSet=CharSet.Unicode)]
    static extern int GetPrivateProfileString(string section,string name,string fallback,StringBuilder value,int size,string path);
    [DllImport("kernel32.dll",CharSet=CharSet.Unicode)]
    static extern bool WritePrivateProfileString(string section,string name,string value,string path);
    static string Read(string key,string fallback){
        var b=new StringBuilder(32);
        GetPrivateProfileString("SampleGrab",key,fallback,b,b.Capacity,FileName);
        return b.ToString();
    }
    public static bool Russian=Read("Language",CultureInfo.CurrentUICulture.TwoLetterISOLanguageName)=="ru";
    public static bool NextRussian=Russian;
    public static bool Intro=Read("Intro","1")!="0";
    public static bool Save(bool russian,bool proxy,bool intro){
        if(proxy!=UseProxy && !SetProxy(proxy))return false;
        if(russian!=NextRussian && !WritePrivateProfileString("SampleGrab","Language",russian?"ru":"en",FileName))return false;
        NextRussian=russian;
        if(intro!=Intro && !WritePrivateProfileString("SampleGrab","Intro",intro?"1":"0",FileName))return false;
        Intro=intro;
        return true;
    }
    public static bool UseProxy=Read("Proxy","0")=="1";
    public static bool SetProxy(bool on){
        if(!WritePrivateProfileString("SampleGrab","Proxy",on?"1":"0",FileName))return false;
        UseProxy=on;return true;
    }
}

internal static class Lang {
    static readonly Dictionary<string,string> English=new Dictionary<string,string>{
        {"Поверх всех окон","Always on top"},
        {"Открыть папку с сэмплами","Open sample folder"},
        {"Свернуть","Minimize"},
        {"Закрыть","Close"},
        {"Открыть аудио или видео с компьютера","Open local audio or video"},
        {"Редактор","Editor"},
        {"Свернуть меню","Collapse sidebar"},
        {"Развернуть меню","Expand sidebar"},
        {"ИНТЕРФЕЙС","INTERFACE"},
        {"СЕТЬ И ОБНОВЛЕНИЯ","NETWORK AND UPDATES"},
        {"Версия","Version"},
        {"Изменения сохраняются автоматически.","Changes are saved automatically."},
        {"Выберите трек, чтобы открыть его снова.","Select a track to open it again."},
        {"Последние треки","Recent tracks"},
        {"Здесь появятся открытые файлы и ссылки.","Files and links you open will appear here."},
        {"Настройки","Settings"},
        {"Язык","Language"},
        {"Готово","Done"},
        {"Проверять обновления при запуске","Check for updates at startup"},
        {"HTTP-прокси для загрузок и обновлений","HTTP proxy for downloads and updates"},
        {"Показывать заставку","Show startup animation"},
        {"Язык изменится после перезапуска.","Language changes after restart."},
        {"Обновить","Update"},
        {"Позже","Later"},
        {"Больше не показывать","Don’t show again"},
        {"Обновление доступно в настройках.","Update is available in Settings."},
        {"Проверяем обновления…","Checking for updates…"},
        {"У вас последняя версия","Up to date"},
        {"Скачать и запустить новую версию в соседней папке?","Download and run the new version in a folder alongside this one?"},
        {"Скачать и запустить установщик обновления?","Download and run the update installer?"},
        {"Редактор закроется. Текущее выделение не сохранится.","The editor will close. The current selection will be lost."},
        {"Загружаем обновление…","Downloading update…"},
        {"Не удалось проверить обновление.","Could not verify the update."},
        {"История","History"},
        {"История пуста","No recent tracks"},
        {"Очистить историю","Clear history"},
        {"Не удалось сохранить историю.","Could not save history."},
        {"Гц","Hz"},
        {"Моно","Mono"},
        {"Стерео","Stereo"},
        {"кан.","ch"},
        {"Файл","File"},
        {"Найти","Find"},
        {"Открыть файл","Open file"},
        {"Загрузить аудио по ссылке YouTube, TikTok или SoundCloud","Load audio from a YouTube, TikTok or SoundCloud link"},
        {"Отменить операцию","Cancel operation"},
        {"Ссылка на YouTube, TikTok или SoundCloud","YouTube, TikTok or SoundCloud link"},
        {"Вставить ссылку из буфера обмена","Paste link"},
        {"Уменьшить масштаб","Zoom out"},
        {"Увеличить масштаб","Zoom in"},
        {"Весь трек","Full track"},
        {"Показать весь трек и выбрать его целиком","Show and select the entire track"},
        {"Выберите источник звука","Choose an audio source"},
        {"Вставьте ссылку или перетащите файл сюда","Paste a link or drop a file here"},
        {"Попробовать на демо","Try the demo"},
        {"Включить или выключить звук","Toggle mute"},
        {"Громкость прослушивания · колесо ±5%","Preview volume · scroll ±5%"},
        {"Громкость прослушивания","Preview volume"},
        {"Мышь — выделение  ·  Колесо — масштаб","Drag to select  ·  Scroll to zoom"},
        {"Слушать / пауза (пробел)","Play / pause (Space)"},
        {"В начало выделения","Return to selection start"},
        {"Повтор выделенного отрывка","Loop selection"},
        {"НАЧАЛО","START"},
        {"Минуты:секунды.мс или секунды. Колесо ±10 мс","Minutes:seconds.ms or seconds. Scroll ±10 ms"},
        {"КОНЕЦ","END"},
        {"ДЛИТЕЛЬНОСТЬ","LENGTH"},
        {"PCM 16 бит, 44,1 кГц, стерео","16-bit stereo PCM, 44.1 kHz"},
        {"MP3, 320 кбит/с","320 kbps MP3"},
        {"Сохранить","Save"},
        {"Сохранить отрывок в Музыка → SampleGrab","Save selection to Music → SampleGrab"},
        {"Потяните мышью в Playlist или Sampler","Drag to the Playlist or Sampler"},
        {"Перетащите в FL Studio","Drag into FL Studio"},
        {"Готов к работе","Ready"},
        {"Завершение…","Closing…"},
        {"Аудио и видео|*.wav;*.mp3;*.m4a;*.ogg;*.opus;*.flac;*.aac;*.webm;*.mp4;*.mkv;*.mov;*.aiff;*.wma|Все файлы|*.*","Audio and video|*.wav;*.mp3;*.m4a;*.ogg;*.opus;*.flac;*.aac;*.webm;*.mp4;*.mkv;*.mov;*.aiff;*.wma|All files|*.*"},
        {"Удерживайте левую кнопку и тяните панель в Playlist.","Hold the left mouse button and drag the bar to the Playlist."},
        {"Откройте один трек или видео, которое разрешено скачивать.","Open a track or video you have permission to download."},
        {"Загрузчик использует автоматические настройки сети.","The downloader uses automatic network settings."},
        {"Системный прокси передаётся загрузчику перед каждым запросом трека.","The Windows proxy is passed to the downloader for each import."},
        {"Отменено","Cancelled"},
        {"Windows 10048 · Нет свободного порта. Повторите через минуту.","Windows 10048 · No port available. Try again in a minute."},
        {"Соединение отклонено. Проверьте, запущен ли прокси.","Connection refused. Check that the proxy is running."},
        {"Ошибка подключения. Подробности при наведении.","Connection failed. Hover here for details."},
        {"Сервис ограничил доступ. Попробуйте другую публичную ссылку или откройте файл.","Access restricted. Try another public link or open a file."},
        {"Запись недоступна. Проверьте ссылку и доступ к ней в браузере.","Recording unavailable. Check the link in your browser."},
        {"Не удалось прочитать аудиодорожку. Попробуйте другой файл.","Could not read the audio track. Try a different file."},
        {"Ошибка загрузки. Подробности при наведении на сообщение.","Download failed. Hover here for details."},
        {"Отмена","Cancel"},
        {"Создаём файл…","Creating file…"},
        {"Открываем запись…","Opening track…"},
        {"   ·   Пробел — слушать выделение. Тяните за края, чтобы уточнить границы.","   ·   Space to play. Drag the handles to trim."},
        {"MP3   ·   320 кбит/с","MP3   ·   320 kbps"},
        {"WAV   ·   44,1 кГц   ·   16 бит   ·   стерео","WAV   ·   44.1 kHz   ·   16-bit stereo"},
        {"Введите время в пределах записи. Например, 01:23.450 или 83,45.","Enter a valid time within the track, such as 01:23.450 or 83.45."},
        {"Вернуть звук","Unmute"},
        {"Выключить звук","Mute"},
        {"Удерживайте кнопку мыши до готовности файла…","Keep holding the mouse button until the file is ready…"},
        {"Сохраняем в папку с сэмплами…","Saving to the samples folder…"},
        {"Сохранено   ·   ","Saved   ·   "},
        {"Файл готов. Перетащите панель ещё раз.","File ready. Drag the bar again."},
        {"Прокси Windows · недоступен","Windows proxy · unavailable"},
        {"Прокси · выкл.","Proxy · off"},
        {"Если используете только VPN, оставьте этот переключатель выключенным.","For a manually configured proxy. A VPN alone doesn’t require this."},
        {"В Windows нет HTTP-прокси. Выключите переключатель для прямого подключения.","No HTTP proxy set in Windows. Turn this off to connect directly."},
        {"Настройте HTTP-прокси в Windows или выключите его в настройках SampleGrab.","Set up an HTTP proxy in Windows or turn it off in SampleGrab settings."},
        {"Отключить прокси и загружать по прямому соединению?","Turn off the proxy and download using a direct connection?"},
        {"Разрешить SampleGrab использовать прокси Windows для загрузок? Параметры Windows не изменятся.","Allow SampleGrab to use the Windows proxy for downloads? Windows settings will stay unchanged."},
        {"Не удалось сохранить параметры.","Unable to save settings."},
        {"Нажмите, чтобы изменить разрешение на прокси Windows.","Click to change permission to use the Windows proxy."},
        {"Прокси Windows · ","Windows proxy · "},
        {"Операция прервана. Проверьте длительность и размер трека.","Process interrupted. Check the track length and size."},
        {"Загрузка аудио   ","Downloading audio   "},
        {"Получаем сведения о записи…","Fetching track details…"},
        {"Получаем аудиодорожку…","Retrieving audio…"},
        {"Нужна ссылка на ролик YouTube, TikTok или трек SoundCloud.","Enter a link to a YouTube or TikTok video or a SoundCloud track."},
        {"Подключение к ","Connecting to "},
        {"Повторная попытка в другом формате…","Trying another audio format…"},
        {"Соединение прервалось. Повтор ","Connection interrupted. Retry "},
        {" из 2…"," of 2…"},
        {"Нет аудио. Выберите отдельный трек до 2 часов и 512 МБ, без прямой трансляции.","No audio. Choose one track up to 2 hours and 512 MB. Live streams are unsupported."},
        {"Подготовка звуковой волны…","Preparing waveform…"},
        {"Нужна запись длиной от 0,01 секунды до 2 часов.","Choose a recording between 0.01 seconds and 2 hours long."},
        {"Проверьте границы.","Check the selection."},
        {"Не удалось включить звук. Проверьте устройство вывода Windows (","Cannot play audio. Check the Windows output device ("},
    };
    public static string T(string key){
        string value;
        return !Options.Russian && English.TryGetValue(key,out value)?value:key;
    }
    public static string Xaml(Stream resource){
        using(var reader=new StreamReader(resource,Encoding.UTF8)){
            return Regex.Replace(reader.ReadToEnd(),"\"([^\"\\r\\n]*)\"",m=>"\""+T(m.Groups[1].Value)+"\"");
        }
    }
}
