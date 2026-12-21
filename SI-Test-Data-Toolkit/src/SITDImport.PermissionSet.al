permissionset 66001 "SI TD IMPORT"
{
    Assignable = true;
    Permissions = page "SI TD Import" = X,
                  codeunit "SI TD Shipment Transfer" = X,
                  codeunit "SI TD Shipment Codec" = X,
                  tabledata "SI Prok Shipment" = RI,
                  tabledata "SI Prok Production Fact" = RI,
                  tabledata "SI Prok Prod Fact Material" = RI;
}
