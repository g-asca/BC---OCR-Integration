namespace KeyFor.KF13.Inbound;

using Microsoft.Inventory.Item;
using Microsoft.Warehouse.Activity;

table 70300 "Whse. Source Line Buffer"
{
    Caption = 'Whse. Source Line Buffer';
    DataClassification = ToBeClassified;
    TableType = Temporary;

    fields
    {
        field(1; "Entry No."; Integer)
        {
            DataClassification = ToBeClassified;
            CaptionML = ENU = 'Entry No.', ITA = 'Nr. movimento';
        }

        field(2; "Session ID"; Integer)
        {
            DataClassification = ToBeClassified;
            CaptionML = ENU = 'Session ID', ITA = 'ID sessione';
        }

        field(10; "Source Type"; Integer)
        {
            DataClassification = ToBeClassified;
            CaptionML = ENU = 'Source Type', ITA = 'Tipo origine';
        }

        field(11; "Source Subtype"; Option)
        {
            DataClassification = ToBeClassified;
            CaptionML = ENU = 'Source Subtype', ITA = 'Sottotipo origine';
            OptionMembers = "0","1","2","3","4","5","6","7","8","9","10";
            OptionCaptionML = ENU = '0,1,2,3,4,5,6,7,8,9,10', ITA = '0,1,2,3,4,5,6,7,8,9,10';
        }

        field(12; "Source Document"; Enum "Warehouse Activity Source Document")
        {
            DataClassification = ToBeClassified;
            CaptionML = ENU = 'Source Document', ITA = 'Documento origine';
        }

        field(13; "Source No."; Code[20])
        {
            DataClassification = ToBeClassified;
            CaptionML = ENU = 'Source No.', ITA = 'Nr. origine';
        }

        field(14; "Source Line No."; Integer)
        {
            DataClassification = ToBeClassified;
            CaptionML = ENU = 'Source Line No.', ITA = 'Nr. riga origine';
        }

        field(20; "Destination Type"; Enum "Destination Type")
        {
            DataClassification = ToBeClassified;
            CaptionML = ENU = 'Destination Type', ITA = 'Tipo destinazione';
        }

        field(21; "Destination No."; Code[20])
        {
            DataClassification = ToBeClassified;
            CaptionML = ENU = 'Destination No.', ITA = 'Nr. destinazione';
        }

        field(30; "Item No."; Code[20])
        {
            DataClassification = ToBeClassified;
            CaptionML = ENU = 'Item No.', ITA = 'Nr. articolo';
            TableRelation = Item."No.";
        }

        field(31; "Variant Code"; Code[10])
        {
            DataClassification = ToBeClassified;
            CaptionML = ENU = 'Variant Code', ITA = 'Cod. variante';
            TableRelation = "Item Variant".Code where("Item No." = field("Item No."));
        }

        field(32; Description; Text[100])
        {
            DataClassification = ToBeClassified;
            CaptionML = ENU = 'Description', ITA = 'Descrizione';
        }

        field(33; "Unit of Measure Code"; Code[10])
        {
            DataClassification = ToBeClassified;
            CaptionML = ENU = 'Unit of Measure Code', ITA = 'Cod. unità di misura';
        }

        field(40; Quantity; Decimal)
        {
            DataClassification = ToBeClassified;
            CaptionML = ENU = 'Quantity', ITA = 'Quantità';
            DecimalPlaces = 0 : 5;
        }

        field(41; "Qty. Outstanding"; Decimal)
        {
            DataClassification = ToBeClassified;
            CaptionML = ENU = 'Qty. Outstanding', ITA = 'Qtà inevasa';
            DecimalPlaces = 0 : 5;
        }

        field(42; "Qty. to Receive"; Decimal)
        {
            DataClassification = ToBeClassified;
            CaptionML = ENU = 'Qty. to Receive', ITA = 'Qtà da ricevere';
            DecimalPlaces = 0 : 5;
            MinValue = 0;
        }

        field(50; "Due Date"; Date)
        {
            DataClassification = ToBeClassified;
            CaptionML = ENU = 'Due Date', ITA = 'Data scadenza';
        }

        field(51; "Document Date"; Date)
        {
            DataClassification = ToBeClassified;
            CaptionML = ENU = 'Document Date', ITA = 'Data documento';
        }

        field(52; "Posting Date"; Date)
        {
            DataClassification = ToBeClassified;
            CaptionML = ENU = 'Posting Date', ITA = 'Data di registrazione';
        }

        field(60; "External Document No."; Code[35])
        {
            DataClassification = ToBeClassified;
            CaptionML = ENU = 'External Document No.', ITA = 'Nr. riferimento';
        }

        field(70; Selected; Boolean)
        {
            DataClassification = ToBeClassified;
            CaptionML = ENU = 'Selected', ITA = 'Selezionato';
        }

        field(80; "Is Header Line"; Boolean)
        {
            DataClassification = ToBeClassified;
            CaptionML = ENU = 'Is Header Line', ITA = 'Riga testata';
        }

        field(81; "Line Sort Order"; Integer)
        {
            DataClassification = ToBeClassified;
            CaptionML = ENU = 'Line Sort Order', ITA = 'Ord. sequenza';
        }
    }

    keys
    {
        key(PK; "Entry No.")
        {
            Clustered = true;
        }
        key(K1; "Session ID", "Source Type", "Source No.", "Source Line No.") { }
        key(K2; "Session ID", "Destination Type", "Destination No.", "Source No.", "Source Line No.") { }
        key(K3; "Source Document", "Source No.", "Line Sort Order", "Due Date", "Source Line No.") { }
    }
}
