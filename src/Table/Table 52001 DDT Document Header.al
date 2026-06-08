table 52001 "DDT Document Header"
{
    Caption = 'DDT Document Header';
    DataClassification = CustomerContent;
    //LookupPageId = "DDT Document List";
    //DrillDownPageId = "DDT Document List";

    fields
    {
        // --- Primary Key ---
        field(1; "Entry No."; Integer)
        {
            Caption = 'Entry No.';
            DataClassification = SystemMetadata;
            AutoIncrement = true;
        }

        // --- Document Info (extracted from bolla) ---
        field(10; "DDT Document No."; Code[50])
        {
            Caption = 'DDT Document No.';
            DataClassification = CustomerContent;
            ToolTip = 'The document number extracted from the bolla (Nr. ricevuta / Nr. for.).';
        }
        field(11; "DDT Document Date"; Date)
        {
            Caption = 'DDT Document Date';
            DataClassification = CustomerContent;
            ToolTip = 'The date extracted from the bolla.';
        }

        // --- Vendor Info (extracted + matched) ---
        field(20; "Vendor VAT Reg. No."; Text[30])
        {
            Caption = 'Vendor VAT Reg. No. (P.IVA)';
            DataClassification = CustomerContent;
            ToolTip = 'Partita IVA extracted from the bolla — used to find the vendor in BC.';
        }
        field(21; "Vendor No."; Code[20])
        {
            Caption = 'Vendor No.';
            DataClassification = CustomerContent;
            TableRelation = Vendor;
            ToolTip = 'BC Vendor resolved from the Partita IVA.';
        }
        field(22; "Vendor Name"; Text[100])
        {
            Caption = 'Vendor Name';
            DataClassification = CustomerContent;
            ToolTip = 'Vendor name extracted from the bolla for reference.';
        }

        // --- PO + Warehouse Receipt Link ---
        field(30; "Purchase Order No."; Code[20])
        {
            Caption = 'Purchase Order No.';
            DataClassification = CustomerContent;
            TableRelation = "Purchase Header"."No." where("Document Type" = const(Order));
            ToolTip = 'The matched open Purchase Order in BC.';
        }
        field(31; "Warehouse Receipt No."; Code[20])
        {
            Caption = 'Warehouse Receipt No.';
            DataClassification = CustomerContent;
            TableRelation = "Warehouse Receipt Header";
            ToolTip = 'The Warehouse Receipt created from this bolla.';
        }

        // --- Status & Processing ---
        field(40; Status; Enum "DDT OCR Status")
        {
            Caption = 'Status';
            DataClassification = SystemMetadata;
            Editable = false;
        }
        field(41; "Error Message"; Text[2048])
        {
            Caption = 'Error Message';
            DataClassification = SystemMetadata;
            Editable = false;
        }

        // --- File Storage ---
        field(50; "File Name"; Text[250])
        {
            Caption = 'File Name';
            DataClassification = CustomerContent;
        }
        field(51; "Raw JSON Response"; Blob)
        {
            Caption = 'Raw JSON Response';
            DataClassification = CustomerContent;
            ToolTip = 'Full JSON response from Azure DI — kept for debugging and reprocessing.';
        }

        // --- Audit ---
        field(60; "Created By"; Code[50])
        {
            Caption = 'Created By';
            DataClassification = EndUserIdentifiableInformation;
            Editable = false;
        }
        field(61; "Created At"; DateTime)
        {
            Caption = 'Created At';
            DataClassification = SystemMetadata;
            Editable = false;
        }
        field(62; "Posted At"; DateTime)
        {
            Caption = 'Posted At';
            DataClassification = SystemMetadata;
            Editable = false;
        }
    }

    keys
    {
        key(PK; "Entry No.") { Clustered = true; }
        key(VendorKey; "Vendor No.", Status) { }
        key(POKey; "Purchase Order No.") { }
        key(StatusKey; Status) { }
    }

    trigger OnInsert()
    begin
        Rec."Created By" := CopyStr(UserId(), 1, 50);
        Rec."Created At" := CurrentDateTime();
        Rec.Status := Rec.Status::New;
    end;

    procedure SetError(ErrorMsg: Text)
    begin
        Rec.Status := Rec.Status::Error;
        Rec."Error Message" := CopyStr(ErrorMsg, 1, 2048);
        Rec.Modify();
    end;

    procedure IsEditable(): Boolean
    begin
        exit(Rec.Status in [Rec.Status::New,
                             Rec.Status::Extracted,
                             Rec.Status::Matched,
                             Rec.Status::Error]);
    end;
}