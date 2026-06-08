page 52005 "DDT OCR Document Field Setup"
{
    Caption = 'DDT OCR Document Field Setup';
    PageType = List;
    ApplicationArea = All;
    UsageCategory = Administration;
    SourceTable = "DDT OCR Document Field";
    InsertAllowed = true;
    DeleteAllowed = true;
    ModifyAllowed = true;

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field("Document Type"; Rec."Document Type")
                {
                    ApplicationArea = All;
                    ToolTip = 'The document type this field applies to (DDT or Invoice).';
                }
                field(Position; Rec.Position)
                {
                    ApplicationArea = All;
                    ToolTip = 'Whether this field is in the document header or body lines.';
                }
                field("Field Name"; Rec."Field Name")
                {
                    ApplicationArea = All;
                    ToolTip = 'The BC field to extract and populate.';
                }
                field(Mandatory; Rec.Mandatory)
                {
                    ApplicationArea = All;
                    ToolTip = 'If enabled, an error is reported when this field is not found in the document.';
                }
                field(Enabled; Rec.Enabled)
                {
                    ApplicationArea = All;
                    ToolTip = 'Uncheck to skip extraction of this field without deleting the record.';
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(InsertDefaults)
            {
                Caption = 'Insert Default Fields';
                ApplicationArea = All;
                Image = Setup;
                Promoted = true;
                PromotedCategory = Process;
                ToolTip = 'Populate the table with the standard DDT field definitions.';

                trigger OnAction()
                var
                    OCRField: Record "DDT OCR Document Field";
                begin
                    OCRField.InsertDefaults();
                    Message('Default fields inserted successfully.');
                end;
            }
        }
    }
}