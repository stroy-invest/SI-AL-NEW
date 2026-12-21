permissionset 66000 "SI TD EXPORT"
{
    Assignable = true;
    Permissions = codeunit "SI TD Shipment Transfer" = X,
                  codeunit "SI TD Shipment Codec" = X,
                  tabledata "SI Prok Shipment" = R,
                  tabledata "SI Prok Production Fact" = R,
                  tabledata "SI Prok Prod Fact Material" = R;
}
