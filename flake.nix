{
  description = "Logos Control node operation UI";

  inputs = {
    logos-module-builder.url = "github:logos-co/logos-module-builder/0.2.5";
    nixpkgs.follows = "logos-module-builder/nixpkgs";

    lez_core.url = "github:3esmit/logos-execution-zone-module/lez_core-v0.4.0-alpha.3";
    delivery_module.url = "github:3esmit/logos-delivery-module/delivery_module-v0.1.10";
    storage_module.url = "github:3esmit/logos-storage-module/storage_module-v2.3.0";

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
