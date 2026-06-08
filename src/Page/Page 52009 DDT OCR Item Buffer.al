page 52010 "DDT OCR Item Buffer"
{
    PageType = StandardDialog;
    SourceTable = "DDT OCR Item Buffer";
    SourceTableTemporary = true;
    Caption = 'Confirm OCR Item';

    layout
    {
        area(Content)
        {
            group(DDTInfo)
            {
                Caption = 'DDT Document';
                field("DDT Doc No."; Rec."DDT Doc No.") { ApplicationArea = All; Editable = false; }
                field("DDT Doc Date"; Rec."DDT Doc Date") { ApplicationArea = All; Editable = false; }
            }
            group(ItemInfo)
            {
                Caption = 'Item';
                field("Item No."; Rec."Item No.") { ApplicationArea = All; }
                field(Description; Rec.Description) { ApplicationArea = All; Editable = false; }
                field(Quantity; Rec.Quantity) { ApplicationArea = All; Editable = false; }
                field("Unit of Measure"; Rec."Unit of Measure") { ApplicationArea = All; Editable = false; }
            }
        }
    }
}