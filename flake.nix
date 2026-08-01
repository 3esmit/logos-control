{
  description = "Logos Control node operation UI";

  inputs = {
    logos-module-builder.url = "github:logos-co/logos-module-builder/0.2.5";
    nixpkgs.follows = "logos-module-builder/nixpkgs";

    lez_core.url = "github:3esmit/logos-execution-zone-module/e50f1628dff936b017ee2ec69e8c99b0cafb69a6";
    delivery_module.url = "github:3esmit/logos-delivery-module/891c43bd6176e17b0aa536ef1aa369bb47e918f4";
    storage_module.url = "github:3esmit/logos-storage-module/1c75ad9d1f02f562e845a2c445421bee6ea425ad";

    delivery_module.inputs.logos-module-builder.follows = "logos-module-builder";
    storage_module.inputs.logos-module-builder.follows = "logos-module-builder";
  };

  outputs = inputs@{ logos-module-builder, ... }:
    logos-module-builder.lib.mkLogosQmlModule {
      src = ./packages/logos_control_ui;
      configFile = ./packages/logos_control_ui/metadata.json;
      flakeInputs = inputs;
    };
}
