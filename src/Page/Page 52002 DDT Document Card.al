page 52002 "DDT Document Card"
{
    Caption = 'DDT Document Card';
    PageType = Document;
    SourceTable = "DDT Document Header";
    UsageCategory = None;
    ApplicationArea = All;

    layout
    {
        area(Content)
        {
            group(General)
            {
                Caption = 'General';
                Editable = IsEditableVar;  // ✅ variable, not procedure call

                field("Entry No."; Rec."Entry No.")
                {
                    ApplicationArea = All;
                    Editable = false;
                }
                field(Status; Rec.Status)
                {
                    ApplicationArea = All;
                    Editable = false;
                    StyleExpr = StatusStyle;
                }
                field("File Name"; Rec."File Name")
                {
                    ApplicationArea = All;
                    Editable = false;
                }
                field("Error Message"; Rec."Error Message")
                {
                    ApplicationArea = All;
                    Editable = false;
                    Visible = true;  // ✅ variable, not Rec.Status = Rec.Status::Error
                    Style = Unfavorable;
                }

                field("Raw JSON Response"; Rec."Raw JSON Response")
                {
                    ApplicationArea = All;
                    Editable = false;
                    MultiLine = true;
                }

            }
            group(DocumentInfo)
            {
                Caption = 'Bolla Info';
                Editable = IsEditableVar;  // ✅

                field("DDT Document No."; Rec."DDT Document No.")
                {
                    ApplicationArea = All;
                }
                field("DDT Document Date"; Rec."DDT Document Date")
                {
                    ApplicationArea = All;
                }
            }
            group(VendorInfo)
            {
                Caption = 'Vendor';
                Editable = IsEditableVar;

                field("Vendor No."; Rec."Vendor No.")
                {
                    ApplicationArea = All;
                }
                field("Vendor Name"; Rec."Vendor Name")
                {
                    ApplicationArea = All;
                    Editable = false;
                }
            }
            group(BCLinks)
            {
                Caption = 'BC Documents';

                field("Purchase Order No."; Rec."Purchase Order No.")
                {
                    ApplicationArea = All;
                    Editable = IsEditableVar;  // ✅
                }
                field("Warehouse Receipt No."; Rec."Warehouse Receipt No.")
                {
                    ApplicationArea = All;
                    Editable = false;
                }
            }
            part(Lines; "DDT Document Lines")
            {
                ApplicationArea = All;
                SubPageLink = "DDT Entry No." = field("Entry No.");
                Editable = IsEditableVar;  // ✅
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
            action(DownloadRawJSON)
            {
                Caption = 'Download Raw JSON';
                ApplicationArea = All;
                Image = ViewDetails;
                Promoted = true;
                PromotedCategory = Process;

                trigger OnAction()
                var
                    RawJsonInStream: InStream;
                    JsonText: Text;
                    TempBlob: Codeunit "Temp Blob";
                    OutStr: OutStream;
                    InStr: InStream;
                    FileName: Text;
                begin
                    Rec.CalcFields("Raw JSON Response");
                    if not Rec."Raw JSON Response".HasValue() then begin
                        Message('No Raw JSON stored for this document.');
                        exit;
                    end;

                    // Read the blob into a text
                    Rec."Raw JSON Response".CreateInStream(RawJsonInStream);
                    RawJsonInStream.ReadText(JsonText);

                    // Write to TempBlob for download
                    TempBlob.CreateOutStream(OutStr, TextEncoding::UTF8);
                    OutStr.WriteText(JsonText);
                    TempBlob.CreateInStream(InStr, TextEncoding::UTF8);

                    FileName := 'RawJSON_' + Format(Rec."Entry No.") + '.json';
                    DownloadFromStream(InStr, 'Save JSON File', '', 'JSON Files (*.json)|*.json', FileName);
                end;
            }
        }
    }

    var
        StatusStyle: Text;
        IsEditableVar: Boolean;
        IsErrorVar: Boolean;
        IsReceiptEnabledVar: Boolean;

    // Called every time the record is loaded/refreshed
    trigger OnAfterGetRecord()
    begin
        UpdatePageState();
    end;

    // Called when a new record is initialized
    trigger OnNewRecord(BelowxRec: Boolean)
    begin
        UpdatePageState();
    end;

    local procedure UpdatePageState()
    begin
        // Editable groups
        IsEditableVar := Rec.IsEditable();

        // Error message visibility
        IsErrorVar := Rec.Status = Rec.Status::Error;

        // Action enabled states
        IsReceiptEnabledVar := Rec.Status = Rec.Status::Matched;

        // Status styling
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