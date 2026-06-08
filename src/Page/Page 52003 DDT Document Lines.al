page 52003 "DDT Document Lines"
{
    Caption = 'DDT Document Lines';
    PageType = ListPart;
    SourceTable = "DDT Document Line";
    AutoSplitKey = true;
    ApplicationArea = All;

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field("Supplier Item No."; Rec."Supplier Item No.")
                {
                    ApplicationArea = All;
                }
                field(Description; Rec.Description)
                {
                    ApplicationArea = All;
                }
                field("Item No."; Rec."Item No.")
                {
                    ApplicationArea = All;
                    StyleExpr = LineStyle;
                }
                field(Quantity; Rec.Quantity)
                {
                    ApplicationArea = All;
                }
                field("Unit of Measure"; Rec."Unit of Measure")
                {
                    ApplicationArea = All;
                }
                field("Qty. on PO"; Rec."Qty. on PO")
                {
                    ApplicationArea = All;
                    Editable = false;
                }
                field("Line Matched"; Rec."Line Matched")
                {
                    ApplicationArea = All;
                    Editable = false;
                }
                field("Match Warning"; Rec."Match Warning")
                {
                    ApplicationArea = All;
                    Editable = false;
                    Style = Attention;
                }
            }
        }
    }

    var
        LineStyle: Text;

    trigger OnAfterGetRecord()
    begin
        if Rec.HasWarning() then
            LineStyle := 'Attention'
        else
            LineStyle := 'Favorable';
    end;
}