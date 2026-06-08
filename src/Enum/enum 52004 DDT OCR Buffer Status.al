enum 52004 "DDT OCR Buffer Status"
{
    Extensible = true;
    CaptionML = ENU = 'OCR Buffer Status', ITA = 'Stato Buffer OCR';

    value(0; " ") { Caption = ' '; }
    value(1; "OK") { CaptionML = ENU = 'OK', ITA = 'OK'; }
    value(2; "Error")
    {
        CaptionML = ENU = 'Error', ITA = 'Errore';
    }
    value(3; "Warning")
    {
        CaptionML = ENU = 'Warning', ITA = 'Avviso';
    }
    value(4; "Manually Overridden")
    {
        CaptionML = ENU = 'Manually Overridden', ITA = 'Modificato Manualmente';
    }
}