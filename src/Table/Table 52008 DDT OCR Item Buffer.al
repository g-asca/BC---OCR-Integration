table 52010 "DDT OCR Item Buffer"
{
    TableType = Temporary;

    fields
    {
        field(1; "Entry No."; Integer) { }
        field(2; "DDT Doc No."; Code[20]) { }
        field(3; "DDT Doc Date"; Date) { }
        field(4; "Item No."; Code[20]) { }
        field(5; "Description"; Text[100]) { }
        field(6; "Quantity"; Decimal) { }
        field(7; "Unit of Measure"; Code[10]) { }
        field(8; "DDT Entry No."; Integer) { }
        field(9; "Line No."; Integer) { }
    }

    keys
    {
        key(PK; "Entry No.") { Clustered = true; }
    }
}