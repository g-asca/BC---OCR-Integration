page 52007 "DDT OCR Import Buffer"
{
    Caption = 'DDT OCR Import Buffer';
    PageType = List;
    ApplicationArea = All;
    UsageCategory = None;
    SourceTable = "DDT OCR Import Buffer";
    InsertAllowed = false;
    DeleteAllowed = false;
    ModifyAllowed = true;

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field("DDT Entry No."; Rec."DDT Entry No.")
                {
                    ApplicationArea = All;
                    Editable = false;
                }
                field("Line No."; Rec."Line No.")
                {
                    ApplicationArea = All;
                    Editable = false;
                }
                field(Position; Rec.Position)
                {
                    ApplicationArea = All;
                    Editable = false;
                }
                field("Field Name"; Rec."Field Name")
                {
                    ApplicationArea = All;
                    Editable = false;
                }
                field("OCR Field Value"; Rec."OCR Field Value")
                {
                    ApplicationArea = All;
                    Editable = false;
                    ToolTip = 'The raw value read from the document.';
                }
                field("Validated Value"; Rec."Validated Value")
                {
                    ApplicationArea = All;
                    Editable = true;
                    Style = StrongAccent;
                    ToolTip = 'The final value to be committed. You can correct it here before confirming.';
                }
                field(Status; Rec.Status)
                {
                    ApplicationArea = All;
                    Editable = false;
                    StyleExpr = StatusStyle;
                }
                field("Error Message"; Rec."Error Message")
                {
                    ApplicationArea = All;
                    Editable = false;
                    Style = Unfavorable;
                }
                field("Manually Overridden"; Rec."Manually Overridden")
                {
                    ApplicationArea = All;
                    Editable = false;
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(MarkOverride)
            {
                Caption = 'Mark as Overridden';
                ApplicationArea = All;
                Image = Edit;
                Promoted = true;
                PromotedCategory = Process;
                ToolTip = 'Mark the current line as manually overridden after editing the Validated Value.';

                trigger OnAction()
                begin
                    Rec."Manually Overridden" := true;
                    Rec.Status := "DDT OCR Buffer Status"::"Manually Overridden";
                    Rec.Modify();
                end;
            }
        }
    }

    var
        StatusStyle: Text;

    trigger OnAfterGetRecord()
    begin
        case Rec.Status of
            "DDT OCR Buffer Status"::Error:
                StatusStyle := 'Unfavorable';
            "DDT OCR Buffer Status"::OK:
                StatusStyle := 'Favorable';
            "DDT OCR Buffer Status"::Warning,
            "DDT OCR Buffer Status"::"Manually Overridden":
                StatusStyle := 'Ambiguous';
            else
                StatusStyle := 'Standard';
        end;
    end;
}