#!/usr/bin/env bash

set -euo pipefail

required_vars=(ZIMBRA_HOSTNAME ZIMBRA_DOMAIN ZIMBRA_ADMIN_PASSWORD_FILE ZIMBRA_TIMEZONE)
for variable in "${required_vars[@]}"; do
    if [[ -z "${!variable:-}" ]]; then
        echo "ERROR: $variable must be set" >&2
        exit 1
    fi
done

if [[ ! "$ZIMBRA_HOSTNAME" =~ ^[A-Za-z0-9.-]+$ || "$ZIMBRA_HOSTNAME" != *.* ]]; then
    echo "ERROR: ZIMBRA_HOSTNAME must be a fully qualified hostname" >&2
    exit 1
fi

if [[ ! "$ZIMBRA_DOMAIN" =~ ^[A-Za-z0-9.-]+$ || "$ZIMBRA_DOMAIN" != *.* ]]; then
    echo "ERROR: ZIMBRA_DOMAIN must be a valid DNS domain" >&2
    exit 1
fi

if [[ ! "$ZIMBRA_TIMEZONE" =~ ^[A-Za-z0-9_+-]+(/[A-Za-z0-9_+-]+)*$ ||
      ! -e "/usr/share/zoneinfo/$ZIMBRA_TIMEZONE" ]]; then
    echo "ERROR: ZIMBRA_TIMEZONE must name a valid timezone" >&2
    exit 1
fi

if [[ ! -r "$ZIMBRA_ADMIN_PASSWORD_FILE" ]]; then
    echo "ERROR: cannot read ZIMBRA_ADMIN_PASSWORD_FILE" >&2
    exit 1
fi

ADMIN_PASSWORD="$(tr -d '\r\n' < "$ZIMBRA_ADMIN_PASSWORD_FILE")"
if [[ ! "$ADMIN_PASSWORD" =~ ^[A-Za-z0-9._-]{12,64}$ ]]; then
    echo "ERROR: the admin password must be 12-64 characters using letters, numbers, '.', '_' or '-'" >&2
    exit 1
fi

if [[ -x /etc/init.d/rsyslog ]]; then
    /etc/init.d/rsyslog start
elif command -v rsyslogd >/dev/null 2>&1; then
    rsyslogd
else
    echo "WARNING: rsyslog is unavailable; continuing without system logger" >&2
fi

if [[ ! -f /opt/zimbra/conf/.docker-initialized ]]; then
    HOST_IP="$(hostname -I | awk '{print $1}')"
    if [[ -z "$HOST_IP" ]]; then
        echo "ERROR: unable to determine the container IPv4 address" >&2
        exit 1
    fi

    LDAP_ADMIN_PASSWORD="$(openssl rand -hex 24)"
    LDAP_AMAVIS_PASSWORD="$(openssl rand -hex 24)"
    LDAP_POSTFIX_PASSWORD="$(openssl rand -hex 24)"
    LDAP_REPLICATION_PASSWORD="$(openssl rand -hex 24)"
    LDAP_ROOT_PASSWORD="$(openssl rand -hex 24)"
    LDAP_BES_PASSWORD="$(openssl rand -hex 24)"
    LDAP_NGINX_PASSWORD="$(openssl rand -hex 24)"

    SETUP_CONFIG="$(mktemp /run/zimbra-setup.XXXXXX)"
    trap 'rm -f "$SETUP_CONFIG"' EXIT
    umask 077
    cat > "$SETUP_CONFIG" <<EOF
ADMINPASSSET="set"
AVDOMAIN="$ZIMBRA_DOMAIN"
AVUSER="admin@$ZIMBRA_DOMAIN"
CREATEADMIN="admin@$ZIMBRA_DOMAIN"
CREATEADMINPASS="$ADMIN_PASSWORD"
CREATEDOMAIN="$ZIMBRA_DOMAIN"
DOCREATEADMIN="yes"
DOCREATEDOMAIN="yes"
DOTRAINSA="yes"
EXPANDMENU="no"
HOSTNAME="$ZIMBRA_HOSTNAME"
HTTPPORT="8080"
HTTPPROXY="TRUE"
HTTPPROXYPORT="80"
HTTPSPORT="8443"
HTTPSPROXYPORT="443"
IMAPPORT="7143"
IMAPPROXYPORT="143"
IMAPSSLPORT="7993"
IMAPSSLPROXYPORT="993"
INSTALL_WEBAPPS="service zimlet zimbra zimbraAdmin"
JAVAHOME="/opt/zimbra/common/lib/jvm/java"
LDAPADMINPASS="$LDAP_ADMIN_PASSWORD"
LDAPADMINPASSSET="set"
LDAPAMAVISPASS="$LDAP_AMAVIS_PASSWORD"
LDAPAMAVISPASSSET="set"
LDAPBESSEARCHSET="set"
LDAPHOST="$ZIMBRA_HOSTNAME"
LDAPNGINXPASSSET="set"
LDAPPORT="389"
LDAPPOSTPASS="$LDAP_POSTFIX_PASSWORD"
LDAPPOSTPASSSET="set"
LDAPREPLICATIONTYPE="master"
LDAPREPPASS="$LDAP_REPLICATION_PASSWORD"
LDAPREPPASSSET="set"
LDAPROOTPASS="$LDAP_ROOT_PASSWORD"
LDAPROOTPASSSET="set"
LDAPSERVERID="2"
MAILBOXDMEMORY="1920"
MAILPROXY="TRUE"
MODE="https"
MYSQLMEMORYPERCENT="30"
POPPORT="7110"
POPPROXYPORT="110"
POPSSLPORT="7995"
POPSSLPROXYPORT="995"
PROXYMODE="https"
REMOVE="no"
RUNARCHIVING="no"
RUNAV="yes"
RUNCBPOLICYD="no"
RUNDKIM="yes"
RUNSA="yes"
RUNVMHA="no"
SERVICEWEBAPP="yes"
SMTPDEST="admin@$ZIMBRA_DOMAIN"
SMTPHOST="$ZIMBRA_HOSTNAME"
SMTPNOTIFY="yes"
SMTPSOURCE="admin@$ZIMBRA_DOMAIN"
SNMPNOTIFY="yes"
SNMPTRAPHOST="$ZIMBRA_HOSTNAME"
SPELLURL="http://$ZIMBRA_HOSTNAME:7780/aspell.php"
STARTSERVERS="yes"
SYSTEMMEMORY="8"
TRAINSAHAM="ham-training@$ZIMBRA_DOMAIN"
TRAINSASPAM="spam-training@$ZIMBRA_DOMAIN"
UIWEBAPPS="yes"
UPGRADE="yes"
USESPELL="yes"
VERSIONUPDATECHECKS="FALSE"
VIRUSQUARANTINE="virus-quarantine@$ZIMBRA_DOMAIN"
ZIMBRA_REQ_SECURITY="yes"
imapd_keystore="/opt/zimbra/conf/imapd.keystore"
imapd_keystore_password="changeit"
ldap_bes_searcher_password="$LDAP_BES_PASSWORD"
ldap_dit_base_dn_config="cn=zimbra"
ldap_nginx_password="$LDAP_NGINX_PASSWORD"
mailboxd_directory="/opt/zimbra/mailboxd"
mailboxd_keystore="/opt/zimbra/mailboxd/etc/keystore"
mailboxd_keystore_password="changeit"
mailboxd_server="jetty"
mailboxd_truststore="/opt/zimbra/common/lib/jvm/java/lib/security/cacerts"
mailboxd_truststore_password="changeit"
postfix_mail_owner="postfix"
postfix_setgid_group="postdrop"
ssl_default_digest="sha256"
zimbraDNSMasterIP="${ZIMBRA_DNS_MASTER_IP:-1.1.1.1}"
zimbraDNSTCPUpstream="no"
zimbraDNSUseTCP="yes"
zimbraDNSUseUDP="yes"
zimbraDefaultDomainName="$ZIMBRA_DOMAIN"
zimbraFeatureBriefcasesEnabled="Enabled"
zimbraFeatureTasksEnabled="Enabled"
zimbraIPMode="ipv4"
zimbraMailProxy="TRUE"
zimbraMtaMyNetworks="127.0.0.0/8 $HOST_IP/32"
zimbraPrefTimeZoneId="$ZIMBRA_TIMEZONE"
zimbraReverseProxyLookupTarget="TRUE"
zimbraVersionCheckInterval="1d"
zimbraVersionCheckNotificationEmail="admin@$ZIMBRA_DOMAIN"
zimbraVersionCheckNotificationEmailFrom="admin@$ZIMBRA_DOMAIN"
zimbraVersionCheckSendNotifications="FALSE"
zimbraWebProxy="TRUE"
zimbra_ldap_userdn="uid=zimbra,cn=admins,cn=zimbra"
zimbra_require_interprocess_security="1"
INSTALL_PACKAGES="zimbra-core zimbra-ldap zimbra-logger zimbra-mta zimbra-snmp zimbra-store zimbra-apache zimbra-spell zimbra-convertd zimbra-memcached zimbra-proxy zimbra-archiving zimbra-onlyoffice zimbra-license-daemon"
EOF

    chmod 0600 "$SETUP_CONFIG"
    /opt/zimbra/libexec/zmsetup.pl -c "$SETUP_CONFIG"
    touch /opt/zimbra/conf/.docker-initialized
    rm -f "$SETUP_CONFIG"
    trap - EXIT
fi

su - zimbra -c "zmcontrol start"

touch /opt/zimbra/log/mailbox.log
chown zimbra:zimbra /opt/zimbra/log/mailbox.log
tail -F /opt/zimbra/log/mailbox.log &
TAIL_PID=$!

shutdown() {
    echo "Stopping Zimbra services..."
    su - zimbra -c "zmcontrol stop" || echo "WARNING: Zimbra services did not stop cleanly" >&2
    kill "$TAIL_PID" 2>/dev/null || true
}

trap shutdown TERM INT
wait "$TAIL_PID"
