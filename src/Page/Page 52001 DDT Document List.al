page 52001 "DDT Document List"
{
    Caption = 'DDT Document List';
    PageType = List;
    SourceTable = "DDT Document Header";
    UsageCategory = Documents;
    ApplicationArea = All;
    CardPageId = "DDT Document Card";
    Editable = false;

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field("Entry No."; Rec."Entry No.")
                {
                    ApplicationArea = All;
                    Visible = false;
                }
                field("DDT Document No."; Rec."DDT Document No.")
                {
                    ApplicationArea = All;
                }
                field("DDT Document Date"; Rec."DDT Document Date")
                {
                    ApplicationArea = All;
                }
                field("Vendor No."; Rec."Vendor No.")
                {
                    ApplicationArea = All;
                }
                field("Vendor Name"; Rec."Vendor Name")
                {
                    ApplicationArea = All;
                }
                field("Purchase Order No."; Rec."Purchase Order No.")
                {
                    ApplicationArea = All;
                }
                field("Warehouse Receipt No."; Rec."Warehouse Receipt No.")
                {
                    ApplicationArea = All;
                }
                field(Status; Rec.Status)
                {
                    ApplicationArea = All;
                    StyleExpr = StatusStyle;
                }
                field("Error Message"; Rec."Error Message")
                {
                    ApplicationArea = All;
                    Visible = false;
                }
                field("File Name"; Rec."File Name")
                {
                    ApplicationArea = All;
                    Visible = false;
                }
                field("Created By"; Rec."Created By")
                {
                    ApplicationArea = All;
                    Visible = false;
                }
                field("Created At"; Rec."Created At")
                {
                    ApplicationArea = All;
                }
            }
        }
        area(FactBoxes)
        {
            systempart(Notes; Notes) { ApplicationArea = All; }
        }
    }

    actions
    {
        area(Processing)
        {
            action(NewDocument)
            {
                Caption = 'Upload DDT';
                ApplicationArea = All;
                Image = Import;
                Promoted = true;
                PromotedCategory = New;
                PromotedIsBig = true;

                trigger OnAction()
                var
                    DDTOCRManager: Codeunit "DDT OCR Manager";
                    FileInStream: InStream;
                    FileName: Text;
                    EntryNo: Integer;
                begin
                    if not UploadIntoStream('Select DDT Document', '', 'PDF Files (*.pdf)|*.pdf|Image Files|*.jpg;*.jpeg;*.png;*.tiff', FileName, FileInStream) then
                        exit;

                    EntryNo := DDTOCRManager.ProcessDocument(FileInStream, FileName);
                    Message('Document uploaded and sent to OCR. Entry No.: %1', EntryNo);
                    CurrPage.Update(false);
                end;
            }
            action(CreateReceipt)
            {
                Caption = 'Create Warehouse Receipt';
                ApplicationArea = All;
                Image = CreateDocument;
                Promoted = true;
                PromotedCategory = Process;
                PromotedIsBig = true;
                trigger OnAction()
                var
                    DDTReceiptCreator: Codeunit "DDT Receipt Creator";
                begin
                    DDTReceiptCreator.CreateWarehouseReceipt(Rec);
                    CurrPage.Update(false);
                end;
            }
        }
    }

    var
        StatusStyle: Text;

    trigger OnAfterGetRecord()
    begin
        case Rec.Status of
            Rec.Status::Error:
                StatusStyle := 'Unfavorable';
            Rec.Status::Posted:
                StatusStyle := 'Favorable';
            Rec.Status::Matched, Rec.Status::ReadyToPost:
                StatusStyle := 'StrongAccent';
            else
                StatusStyle := 'Standard';
        end;
    end;
}