enum 52001 "DDT OCR Document Type"
{
    Extensible = true;
    CaptionML = ENG = 'OCR Document Type', ITA = 'Tipo Documento OCR';

    value(0; " ") { Caption = ' '; }
    value(1; "DDT") { CaptionML = ENG = 'DDT', ITA = 'DDT'; }
    value(2; "Invoice") { CaptionML = ENG = 'Invoice', ITA = 'Fattura'; }
}