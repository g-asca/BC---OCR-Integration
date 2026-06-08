enum 52000 "DDT OCR Status"
{
    Extensible = true;

    value(0; New) { Caption = 'New'; }
    value(1; Sent) { Caption = 'Sent to OCR'; }
    value(2; Extracted) { Caption = 'Data Extracted'; }
    value(3; Matched) { Caption = 'Matched to PO'; }
    value(4; ReadyToPost) { Caption = 'Ready to Post'; }
    value(5; Posted) { Caption = 'Posted'; }
    value(6; Error) { Caption = 'Error'; }
}