table 52003 "DDT Item Mapping"
{
    Caption = 'DDT Item Mapping';
    DataClassification = CustomerContent;
    LookupPageId = "DDT Item Mapping";
    DrillDownPageId = "DDT Item Mapping";

    fields
    {
        field(1; "Vendor No."; Code[20])
        {
            Caption = 'Vendor No.';
            DataClassification = CustomerContent;
            TableRelation = Vendor;
            NotBlank = true;
        }
        field(2; "Supplier Item No."; Code[50])
        {
            Caption = 'Supplier Item No.';
            DataClassification = CustomerContent;
            NotBlank = true;
            ToolTip = 'The item code as printed on the supplier bolla.';
        }
        field(10; "Item No."; Code[20])
        {
            Caption = 'BC Item No.';
            DataClassification = CustomerContent;
            TableRelation = Item;
            NotBlank = true;
            ToolTip = 'The corresponding BC item number.';
        }
        field(11; "Unit of Measure Code"; Code[10])
        {
            Caption = 'Unit of Measure';
            DataClassification = CustomerContent;
            TableRelation = "Unit of Measure";
            ToolTip = 'Override UoM mapping if supplier uses different unit names.';
        }
        field(20; Description; Text[200])
        {
            Caption = 'Description';
            DataClassification = CustomerContent;
            ToolTip = 'Optional: supplier description for reference.';
        }
    }

    keys
    {
        key(PK; "Vendor No.", "Supplier Item No.") { Clustered = true; }
        key(ItemKey; "Item No.") { }
    }

    // Try to find a BC Item No. from supplier code, fallback to Item Reference table
    procedure FindItemNo(VendorNo: Code[20]; SupplierItemNo: Code[50]; Description: Text[200]): Code[20]
    var
        DDTItemMapping: Record "DDT Item Mapping";
        ItemReference: Record "Item Reference";
        Item: Record Item;
    begin
        // 1st: check our own mapping table
        if DDTItemMapping.Get(VendorNo, SupplierItemNo) then
            exit(DDTItemMapping."Item No.");

        // 2nd: check BC native Item Reference table (vendor cross-references)
        ItemReference.SetRange("Reference Type", ItemReference."Reference Type"::Vendor);
        ItemReference.SetRange("Reference Type No.", VendorNo);
        ItemReference.SetRange("Reference No.", SupplierItemNo);
        if ItemReference.FindFirst() then
            exit(ItemReference."Item No.");

        // 3rd: try direct match on Item No. (in case supplier uses same code)
        if Item.Get(SupplierItemNo) then
            exit(Item."No.");

        // 4th: try description match on Item table
        Item.SetRange(Description, CopyStr(Description, 1, 100));
        if Item.FindFirst() then
            exit(Item."No.");

        // No match found
        exit('');
    end;
}