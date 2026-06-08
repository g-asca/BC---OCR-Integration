namespace KeyFor.KF13.Inbound;

using Microsoft.Warehouse.Document;
using Microsoft.Sales.Customer;
using Microsoft.Purchases.Vendor;
using Microsoft.Inventory.Location;

tableextension 52000 "Warehouse Receipt Header" extends "Warehouse Receipt Header"
{
    fields
    {
        field(52000; "Destionation Type"; Enum "Destination Type")
        {
            DataClassification = ToBeClassified;
            CaptionML = ENU = 'Destination Type', ITA = 'Tipo Destinazione';
        }

        field(52001; "Destination No."; Code[20])
        {
            DataClassification = ToBeClassified;
            CaptionML = ENU = 'Destination No.', ITA = 'N. Destinazione';
            TableRelation = if ("Destionation Type" = const(Customer)) Customer."No."
            else if ("Destionation Type" = const(Vendor)) Vendor."No."
            else if ("Destionation Type" = const(Location)) Location.Code;
        }
    }
}
