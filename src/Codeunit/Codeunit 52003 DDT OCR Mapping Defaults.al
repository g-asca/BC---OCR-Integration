codeunit 52003 "DDT OCR Mapping Defaults"
{
    procedure InsertGlobalDefaults()
    begin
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
        InsertGlobal("DDT OCR Field Name"::"Vendor Shipment No.", 'Nr. ricevuta');
        InsertGlobal("DDT OCR Field Name"::"Vendor Shipment No.", 'Nr.');
        InsertGlobal("DDT OCR Field Name"::"Posting Date", 'Data');
        InsertGlobal("DDT OCR Field Name"::"Posting Date", 'Data documento');
        InsertGlobal("DDT OCR Field Name"::"Posting Date", 'Data Documento');
        InsertGlobal("DDT OCR Field Name"::"Posting Date", 'Data DDT');
        InsertGlobal("DDT OCR Field Name"::"Posting Date", 'Data bolla');
        InsertGlobal("DDT OCR Field Name"::"Posting Date", 'Data trasporto');
        InsertGlobal("DDT OCR Field Name"::"Posting Date", 'Data emissione');
        InsertGlobal("DDT OCR Field Name"::"Vendor Name", 'Fornitore');
        InsertGlobal("DDT OCR Field Name"::"Vendor Name", 'Ragione Sociale');
        InsertGlobal("DDT OCR Field Name"::"Vendor Name", 'Cedente');
        InsertGlobal("DDT OCR Field Name"::"Vendor Name", 'Mittente');
    end;

    procedure InsertDefaultsForVendor(VendorNo: Code[20])
    begin
        InsertIfNotExists(VendorNo, "DDT OCR Field Name"::"Vendor Shipment No.", 'Numero DDT');
        InsertIfNotExists(VendorNo, "DDT OCR Field Name"::"Vendor Shipment No.", 'N. DDT');
        InsertIfNotExists(VendorNo, "DDT OCR Field Name"::"Vendor Shipment No.", 'Nr.');
        InsertIfNotExists(VendorNo, "DDT OCR Field Name"::"Posting Date", 'Data');
        InsertIfNotExists(VendorNo, "DDT OCR Field Name"::"Posting Date", 'Data documento');
        InsertIfNotExists(VendorNo, "DDT OCR Field Name"::"Posting Date", 'Data trasporto');
        InsertIfNotExists(VendorNo, "DDT OCR Field Name"::"No.", 'Cod. Art.');
        InsertIfNotExists(VendorNo, "DDT OCR Field Name"::"No.", 'Nr.');
        InsertIfNotExists(VendorNo, "DDT OCR Field Name"::Quantity, 'Quantità');
    end;

    local procedure InsertGlobal(FieldName: Enum "DDT OCR Field Name"; OCRName: Text[100])
    var
        Mapping: Record "DDT OCR Field Mapping";
    begin
        if Mapping.Get('*', "DDT OCR Document Type"::DDT, FieldName, CopyStr(OCRName, 1, 100)) then
            exit;
        Mapping.Init();
        Mapping.Global := true;
        Mapping."Vendor No." := '*';
        Mapping."Document Type" := "DDT OCR Document Type"::DDT;
        Mapping."Field Name" := FieldName;
        Mapping."OCR Name" := CopyStr(OCRName, 1, 100);
        Mapping.Enabled := true;
        Mapping.Insert(false);
    end;

    local procedure InsertIfNotExists(VendorNo: Code[20]; FieldName: Enum "DDT OCR Field Name"; OCRName: Text[100])
    var
        Mapping: Record "DDT OCR Field Mapping";
    begin
        if Mapping.Get(VendorNo, "DDT OCR Document Type"::DDT, FieldName, CopyStr(OCRName, 1, 100)) then
            exit;
        Mapping.Init();
        Mapping."Vendor No." := VendorNo;
        Mapping."Document Type" := "DDT OCR Document Type"::DDT;
        Mapping."Field Name" := FieldName;
        Mapping."OCR Name" := CopyStr(OCRName, 1, 100);
        Mapping.Enabled := true;
        Mapping.Insert(false);
    end;
}