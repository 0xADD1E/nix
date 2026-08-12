{ lib, ... }: {
  services.davmail = {
    enable = true;
    #imitateOutlook=true;
    settings = {
      "davmail.mode" = "O365Modern";
      "davmail.disableGuiNotifications" = false;
      "davmail.showStartupBanner" = true;
      "davmail.disableUpdateCheck" = true;
      "davmail.enableKeepAlive" = true;
      "davmail.enableTray" = true;

      "davmail.server" = false;
      "davmail.authentication" = "O365Interactive";
      "davmail.enableOidc" = false;
    };
  };
  accounts.email.accounts = {
    Prompt = rec {
      enable = true;
      flavor = "davmail";

      address = lib.strings.join "@" [ "kaja" "weareprompt.com" ];
      userName = address;

      realName = "Addison Morrison";
      signature = {
        showSignature = "append";
        text = ''
          Best wishes,
          Addison
        '';
      };
      thunderbird.enable = true;
      thunderbird.settings = id: {
        "mail.server.server_${id}.socketType" = 0;
      };
    };
    XoalaKaja = rec {
      enable = true;
      flavor = "davmail";

      address = lib.strings.join "@" [ "karolina.liskova" "xoala.com" ];
      userName = address;

      realName = "Karolina Liskova";
      signature = {
        showSignature = "append";
        text = ''
          Best wishes,
          Kaja 
        '';
      };
      thunderbird.enable = true;
      thunderbird.settings = id: {
        "mail.server.server_${id}.socketType" = 0;
      };
    };
    #XoalaAddison= rec {
    #  enable=true;
    #  flavor = "davmail";

    #  address = lib.strings.join "@" ["addison.morrison" "xoala.com"];
    #  userName = lib.strings.join "@" ["karolina.liskova" "xoala.com"];

    #  realName = "Addison Morrison";
    #  signature = {
    #    showSignature = "append";
    #    text = ''
    #      Best wishes,
    #      Addison
    #    '';
    #  };
    #  thunderbird.enable = true;
    #  thunderbird.settings = id: {
    #    "mail.server.server_${id}.socketType" = 0;
    #  };
    #};
    AlchemyOld = rec {
      enable = true;
      flavor = "davmail";

      address = lib.strings.join "@" [ "kaja.liskova" "alchemy-markets.com" ];
      userName = address;

      realName = "Karolina Liskova";
      signature = {
        showSignature = "append";
        text = ''
          Best wishes,
          Kaja 
        '';
      };
      thunderbird.enable = true;
      thunderbird.settings = id: {
        "mail.server.server_${id}.socketType" = 0;
      };
    };
    AlchemyMarkets = {
      enable = true;
      flavor = "gmail.com";

      address = lib.strings.join "@" [ "kaja.liskova" "alchemymarkets.com" ];

      realName = "Karolina Liskova";
      signature = {
        showSignature = "append";
        text = ''
          Best wishes,
          Kaja
        '';
      };
      thunderbird.enable = true;
    };
    AlchemyPrime = {
      enable = true;
      flavor = "gmail.com";

      address = lib.strings.join "@" [ "kaja.liskova" "alchemymarkets.co.uk" ];

      realName = "Karolina Liskova";
      signature = {
        showSignature = "append";
        text = ''
          Best wishes,
          Kaja
        '';
      };
      thunderbird.enable = true;
    };
    Fxify = {
      enable = true;
      flavor = "gmail.com";

      address = lib.strings.join "@" [ "kaja.liskova" "fxify.com" ];

      realName = "Karolina Liskova";
      signature = {
        showSignature = "append";
        text = ''
          Best wishes,
          Kaja
        '';
      };
      thunderbird.enable = true;
    };
    Fxpig = {
      enable = true;
      flavor = "gmail.com";

      address = lib.strings.join "@" [ "kaja.liskova" "old.fxpig.com" ];

      realName = "Karolina Liskova";
      signature = {
        showSignature = "append";
        text = ''
          Best wishes,
          Kaja
        '';
      };
      thunderbird.enable = true;
    };
    GetStevenK = {
      enable = true;
      flavor = "gmail.com";

      address = lib.strings.join "@" [ "karolina" "peiapps.com" ];

      realName = "Karolina Liskova";
      signature = {
        showSignature = "append";
        text = ''
          Best wishes,
          Kaja
        '';
      };
      thunderbird.enable = true;
    };
    GetStevenA = {
      enable = true;
      flavor = "gmail.com";

      address = lib.strings.join "@" [ "addison.morrison" "peiapps.com" ];

      realName = "Addison Morrison";
      signature = {
        showSignature = "append";
        text = ''
          Best wishes,
          Addison
        '';
      };
      thunderbird.enable = true;
    };
  };
}
