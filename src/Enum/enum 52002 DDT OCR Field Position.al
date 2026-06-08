enum 52002 "DDT OCR Field Position"
{
    Extensible = true;
    CaptionML = ENU = 'OCR Field Position', ITA = 'Posizione Campo OCR';

    value(0; " ") { Caption = ' '; }
    value(1; "Header")
    {
        CaptionML = ENU = 'Header', ITA = 'Intestazione';
    }
    value(2; "Body")
    {
        CaptionML = ENU = 'Body', ITA = 'Righe';
    }
}