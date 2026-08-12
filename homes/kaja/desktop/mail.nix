{ lib, config, pkgs, ... }:
{
  programs.onepassword-secrets = {
    enable = lib.mkDefault true;
    secrets = {
      mailPersonalPassword = {
        reference = "op://opnix/Fastmail-0xadd1e.me/password";
        path = ".config/localmail/personal_password";
      };
    };
  };
  programs.thunderbird = {
    enable = true;
    profiles.default = {
      isDefault = true;
      #accountsOrder = [];
      #calendarAccountsOrder=[];
    };
  };

  accounts.email.accounts = {
    Personal = {
      enable = true;
      primary = true;

      realName = "Addison Morrison";
      signature = {
        showSignature = "append";
        text = ''
          Best wishes,
          Addison
        '';
      };

      flavor = "fastmail.com";
      folders.trash = "Archive";
      address = lib.strings.join "@" [ "me" "0xadd1e.me" ];
      passwordCommand = "cat ${config.programs.onepassword-secrets.secretPaths.mailPersonalPassword}";

      # Try out the neomutt/notmuch/msmtp/offlineimap world
      aerc = { enable = true; };
      meli = { enable = true; };
      neomutt = { enable = true; };
      notmuch = { enable = true; neomutt.enable = true; };
      msmtp = { enable = true; };
      mbsync = {
        enable = true;
        create = "maildir";
        #subFolders="Maildir++";
      };
      imapnotify = {
        enable = true;
        boxes = [ "INBOX" ];
        onNotify = "${config.programs.mbsync.package}/bin/mbsync Personal:INBOX && ${pkgs.notmuch}/bin/notmuch new";
        onNotifyPost = "${pkgs.libnotify}/bin/notify-send 'New mail arrived'";
      };

      # And more normal mail clients
      thunderbird = {
        enable = true;
        settings = id: {
          "mail.server.server_${id}.check_new_mail" = false;
        };
      };

    };
  };
}
