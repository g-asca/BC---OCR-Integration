namespace KeyFor.KF13.Inbound;

enum 52005 "Destination Type"
{
    CaptionML = ENU = 'Destination Type', ITA = 'Tipo Destinazione';
    Extensible = true;

    value(0; " ")
    {
        CaptionML = ENU = ' ', ITA = ' ';
    }

    value(1; Customer)
    {
        CaptionML = ENU = 'Customer', ITA = 'Cliente';
    }

    value(2; Vendor)
    {
        CaptionML = ENU = 'Vendor', ITA = 'Fornitore';
    }

    value(3; Location)
    {
        CaptionML = ENU = 'Location', ITA = 'Ubicazione';
    }
}
