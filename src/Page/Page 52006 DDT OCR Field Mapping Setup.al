page 52006 "DDT OCR Field Mapping Setup"
{
    Caption = 'DDT OCR Field Mapping Setup';
    PageType = List;
    ApplicationArea = All;
    UsageCategory = Administration;
    SourceTable = "DDT OCR Field Mapping";
    InsertAllowed = true;
    DeleteAllowed = true;
    ModifyAllowed = true;

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field(Global; Rec.Global)
                {
                    ApplicationArea = All;
                    CaptionML = ENU = 'Global (all vendors)', ITA = 'Globale (tutti i fornitori)';
                    ToolTipML = ENU = 'If ticked, this label applies to all vendors.',
                                ITA = 'Se spuntato, questa etichetta si applica a tutti i fornitori.';

                    trigger OnValidate()
                    begin
                        if Rec.Global then
                            Rec."Vendor No." := '*'
                        else
                            Rec."Vendor No." := '';
                    end;
                }
                field("Vendor No."; Rec."Vendor No.")
                {
                    ApplicationArea = All;
                    Editable = not Rec.Global;
                    ShowMandatory = not Rec.Global;
                    ToolTipML = ENU = 'The vendor this label mapping applies to. Leave blank for global mappings.',
                                ITA = 'Il fornitore a cui si applica questa etichetta. Lascia vuoto per le etichette globali.';
                }
                field("Document Type"; Rec."Document Type")
                {
                    ApplicationArea = All;
                    ToolTipML = ENU = 'The document type: DDT or Invoice.',
                                ITA = 'Il tipo documento: DDT o Fattura.';
                    ShowMandatory = true;
                }
                field("Field Name"; Rec."Field Name")
                {
                    ApplicationArea = All;
                    ToolTipML = ENU = 'The BC field this OCR label maps to.',
                                ITA = 'Il campo BC a cui corrisponde questa etichetta OCR.';
                    ShowMandatory = true;
                }
                field("OCR Name"; Rec."OCR Name")
                {
                    ApplicationArea = All;
                    ShowMandatory = true;
                    ToolTipML = ENU = 'The exact label text as printed on the document, e.g. "Numero DDT".',
                                ITA = 'Il testo esatto dell etichetta sul documento, es. "Numero DDT".';
                }
                field(Enabled; Rec.Enabled)
                {
                    ApplicationArea = All;
                    ToolTipML = ENU = 'Disable to ignore this mapping without deleting it.',
                                ITA = 'Disabilita per ignorare questa mappatura senza eliminarla.';
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(InsertGlobalDefaults)
            {
                CaptionML = ENU = 'Load Starter Labels', ITA = 'Carica Etichette Base';
                ApplicationArea = All;
                Image = Default;
                Promoted = true;
                PromotedCategory = Process;
                PromotedIsBig = true;

                trigger OnAction()
                var
                    MappingDefaults: Codeunit "DDT OCR Mapping Defaults";
                begin
                    MappingDefaults.InsertGlobalDefaults();
                    CurrPage.Update(false);
                    Message('Default global label mappings inserted successfully.');
                end;
            }

            action(InsertDefaultsForVendor)
            {
                CaptionML = ENU = 'Insert Defaults for Vendor', ITA = 'Inserisci Predefiniti per Fornitore';
                ApplicationArea = All;
                Image = Setup;
                Promoted = true;
                PromotedCategory = Process;

                trigger OnAction()
                var
                    MappingDefaults: Codeunit "DDT OCR Mapping Defaults";
                    VendorNo: Code[20];
                    Vendor: Record Vendor;
                begin
                    // Ask user to pick a vendor
                    if not Vendor.SelectVendor(Vendor) then
                        exit;

                    VendorNo := Vendor."No.";
                    MappingDefaults.InsertDefaultsForVendor(VendorNo);
                    CurrPage.Update(false);
                    Message('Default mappings inserted for vendor %1 - %2.', VendorNo, Vendor.Name);
                end;
            }
        }
    }

    local procedure InsertDefaultGlobalMappings()
    begin
        // Vendor Shipment No.
        InsertGlobal("DDT OCR Field Name"::"Vendor Shipment No.", 'Numero DDT');
        InsertGlobal("DDT OCR Field Name"::"Vendor Shipment No.", 'N. DDT');
        InsertGlobal("DDT OCR Field Name"::"Vendor Shipment No.", 'Nr. DDT');
        InsertGlobal("DDT OCR Field Name"::"Vendor Shipment No.", 'Numero bolla');
        InsertGlobal("DDT OCR Field Name"::"Vendor Shipment No.", 'N. Bolla');
        InsertGlobal("DDT OCR Field Name"::"Vendor Shipment No.", 'Bolla N.');
        InsertGlobal("DDT OCR Field Name"::"Vendor Shipment No.", 'Numero documento');
        InsertGlobal("DDT OCR Field Name"::"Vendor Shipment No.", 'N. Documento');
        InsertGlobal("DDT OCR Field Name"::"Vendor Shipment No.", 'DDT N.');
        InsertGlobal("DDT OCR Field Name"::"Vendor Shipment No.", 'Rif. Documento');
        InsertGlobal("DDT OCR Field Name"::"Vendor Shipment No.", 'Nr.');
        // Posting Date
        InsertGlobal("DDT OCR Field Name"::"Posting Date", 'Data');
        InsertGlobal("DDT OCR Field Name"::"Posting Date", 'Data documento');
        InsertGlobal("DDT OCR Field Name"::"Posting Date", 'Data Documento');
        InsertGlobal("DDT OCR Field Name"::"Posting Date", 'Data DDT');
        InsertGlobal("DDT OCR Field Name"::"Posting Date", 'Data bolla');
        InsertGlobal("DDT OCR Field Name"::"Posting Date", 'Data trasporto');
        InsertGlobal("DDT OCR Field Name"::"Posting Date", 'Data emissione');
        // Vendor VAT
        InsertGlobal("DDT OCR Field Name"::"Vendor VAT Reg. No.", 'P. IVA Fornitore');
        InsertGlobal("DDT OCR Field Name"::"Vendor VAT Reg. No.", 'P.IVA');
        InsertGlobal("DDT OCR Field Name"::"Vendor VAT Reg. No.", 'Partita IVA');
        InsertGlobal("DDT OCR Field Name"::"Vendor VAT Reg. No.", 'Partita IVA Fornitore');
        // Vendor Name
        InsertGlobal("DDT OCR Field Name"::"Vendor Name", 'Fornitore');
        InsertGlobal("DDT OCR Field Name"::"Vendor Name", 'Ragione Sociale');
        InsertGlobal("DDT OCR Field Name"::"Vendor Name", 'Cedente');
        InsertGlobal("DDT OCR Field Name"::"Vendor Name", 'Mittente');
    end;

    local procedure InsertGlobal(FieldName: Enum "DDT OCR Field Name"; OCRName: Text[100])
    var
        Mapping: Record "DDT OCR Field Mapping";
    begin
        // Use '*' as the vendor placeholder for global rows
        if Mapping.Get('*', "DDT OCR Document Type"::DDT, FieldName, OCRName) then
            exit; // already exists

        Mapping.Init();
        Mapping.Global := true;
        Mapping."Vendor No." := '*';
        Mapping."Document Type" := "DDT OCR Document Type"::DDT;
        Mapping."Field Name" := FieldName;
        Mapping."OCR Name" := CopyStr(OCRName, 1, 100);
        Mapping.Enabled := true;
        Mapping.Insert(false); // false = skip trigger validation on Vendor No.
    end;

    local procedure DoInsertDefaultsForVendor(VendorNo: Code[20])
    begin
        InsertIfNotExists(VendorNo, "DDT OCR Document Type"::DDT, "DDT OCR Field Name"::"Vendor Shipment No.", 'Numero DDT');
        InsertIfNotExists(VendorNo, "DDT OCR Document Type"::DDT, "DDT OCR Field Name"::"Vendor Shipment No.", 'N. DDT');
        InsertIfNotExists(VendorNo, "DDT OCR Document Type"::DDT, "DDT OCR Field Name"::"Vendor Shipment No.", 'Nr.');
        InsertIfNotExists(VendorNo, "DDT OCR Document Type"::DDT, "DDT OCR Field Name"::"Posting Date", 'Data');
        InsertIfNotExists(VendorNo, "DDT OCR Document Type"::DDT, "DDT OCR Field Name"::"Posting Date", 'Data documento');
        InsertIfNotExists(VendorNo, "DDT OCR Document Type"::DDT, "DDT OCR Field Name"::"Posting Date", 'Data trasporto');
        InsertIfNotExists(VendorNo, "DDT OCR Document Type"::DDT, "DDT OCR Field Name"::"Vendor VAT Reg. No.", 'P. IVA Fornitore');
        InsertIfNotExists(VendorNo, "DDT OCR Document Type"::DDT, "DDT OCR Field Name"::"Vendor VAT Reg. No.", 'Partita IVA');
        InsertIfNotExists(VendorNo, "DDT OCR Document Type"::DDT, "DDT OCR Field Name"::"No.", 'Cod. Art.');
        InsertIfNotExists(VendorNo, "DDT OCR Document Type"::DDT, "DDT OCR Field Name"::"No.", 'Nr.');
        InsertIfNotExists(VendorNo, "DDT OCR Document Type"::DDT, "DDT OCR Field Name"::Quantity, 'Quantità');
    end;

    local procedure InsertIfNotExists(VendorNo: Code[20]; DocType: Enum "DDT OCR Document Type"; FieldName: Enum "DDT OCR Field Name"; OCRName: Text[100])
    var
        Mapping: Record "DDT OCR Field Mapping";
    begin
        if Mapping.Get(VendorNo, DocType, FieldName, OCRName) then
            exit;

        Mapping.Init();
        Mapping."Vendor No." := VendorNo;
        Mapping."Document Type" := DocType;
        Mapping."Field Name" := FieldName;
        Mapping."OCR Name" := CopyStr(OCRName, 1, 100);
        Mapping.Enabled := true;
        Mapping.Insert(false);
    end;
}