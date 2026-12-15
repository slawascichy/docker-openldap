#!/bin/bash
set -o pipefail
echo "**************************"
echo "* Starting OpenLDAP Server "
echo "**************************"

export SLAPD_URLS="ldap:/// ldapi:/// ldaps:///"
export SLAPD_OPTIONS="/etc/ldap/slapd.d"
export LDAP_INIT_FILE=/etc/ldap/slapd.ldif
export LDAP_BASE_FILE=/etc/ldap/base.ldif
export WORKSPACE=/opt/modify
export LDAP_INIT_FLAG_FILE=/var/lib/ldap/ldap.init
ulimit -n 8192
mkdir -p /var/run/slapd
chown -R openldap:openldap /var/run/slapd
chmod 755 /var/run/slapd

initDatabase() {
    LDAP_ROOT_PASSWD_ENCRYPTED=`slappasswd -h {SSHA} -s $LDAP_ROOT_PASSWD`
    echo "Init slapd.ldif..."
    cp -f /etc/ldap/slapd.ldif.docker-init $LDAP_INIT_FILE
    sed -i "s|LDAP_OLC_SUFFIX|${LDAP_OLC_SUFFIX}|g" $LDAP_INIT_FILE
    sed -i "s|LDAP_ROOT_DN|${LDAP_ROOT_DN}|g" $LDAP_INIT_FILE
    sed -i "s|LDAP_ROOT_PASSWD_ENCRYPTED|${LDAP_ROOT_PASSWD_ENCRYPTED}|g" $LDAP_INIT_FILE
    sed -i "s|LDAP_OLC_ACCESS|${LDAP_OLC_ACCESS}|g" $LDAP_INIT_FILE

    echo "Starting LDAP..."
    slapadd -n 0 -F /etc/ldap/slapd.d -l $LDAP_INIT_FILE
    chown -R openldap:openldap /etc/ldap/slapd.d
    /usr/sbin/slapd -u openldap -g openldap -h "$SLAPD_URLS" -F $SLAPD_OPTIONS
    cd $WORKSPACE
      
    echo "Applay init scripts START"
    
    echo "Step 000-add-lastbind.ldif..."
    LDIF_FILE=$WORKSPACE/000-add-lastbind.ldif
    cp -f $WORKSPACE/000-add-lastbind.ldif.docker-init $LDIF_FILE
    ldapadd -Y EXTERNAL -H ldapi:/// -f $LDIF_FILE
    
    echo "Step 001-add-ppolicy.ldif..."
    LDIF_FILE=$WORKSPACE/001-add-ppolicy.ldif
    cp -f $WORKSPACE/001-add-ppolicy.ldif.docker-init $LDIF_FILE
    sed -i "s|LDAP_OLC_SUFFIX|${LDAP_OLC_SUFFIX}|g" $LDIF_FILE
    ldapadd -Y EXTERNAL -H ldapi:/// -f $LDIF_FILE
    
    echo "Step 002-base.ldif..."
    LDAP_TECHNICAL_USER_ENCRYPTED=`slappasswd -h {SSHA} -s $LDAP_TECHNICAL_USER_PASSWD`
    LDIF_FILE=$WORKSPACE/002-base.ldif
    cp -f $WORKSPACE/002-base.ldif.docker-init $LDIF_FILE
    sed -i "s|LDAP_OLC_SUFFIX|${LDAP_OLC_SUFFIX}|g" $LDIF_FILE
    sed -i "s|LDAP_ORG_DC|${LDAP_ORG_DC}|g" $LDIF_FILE
    sed -i "s|LDAP_ROOT_DN|${LDAP_ROOT_DN}|g" $LDIF_FILE
    sed -i "s|LDAP_ROOT_CN|${LDAP_ROOT_CN}|g" $LDIF_FILE
    sed -i "s|LDAP_TECHNICAL_USER_CN|${LDAP_TECHNICAL_USER_CN}|g" $LDIF_FILE
    sed -i "s|LDAP_TECHNICAL_USER_ENCRYPTED|${LDAP_TECHNICAL_USER_ENCRYPTED}|g" $LDIF_FILE
    ldapadd -Y EXTERNAL -H ldapi:/// -f $LDIF_FILE

    echo "Step 003-add-ppolicy-default.ldif..."
    LDIF_FILE=$WORKSPACE/003-add-ppolicy-default.ldif
    cp -f $WORKSPACE/003-add-ppolicy-default.ldif.docker-init $LDIF_FILE
    sed -i "s|LDAP_OLC_SUFFIX|${LDAP_OLC_SUFFIX}|g" $LDIF_FILE
    ldapadd -Y EXTERNAL -H ldapi:/// -f $LDIF_FILE
    
    echo "Step 004-sample-entries.ldif..."
    LDIF_FILE=$WORKSPACE/004-sample-entries.ldif
    cp -f $WORKSPACE/004-sample-entries.ldif.docker-init $LDIF_FILE
    sed -i "s|LDAP_OLC_SUFFIX|${LDAP_OLC_SUFFIX}|g" $LDIF_FILE
    sed -i "s|LDAP_ROOT_PASSWD_ENCRYPTED|${LDAP_ROOT_PASSWD_ENCRYPTED}|g" $LDIF_FILE
    ldapadd -Y EXTERNAL -H ldapi:/// -f $LDIF_FILE
    
    echo "Step 005-add-ppolicy-technical.ldif..."
    LDIF_FILE=$WORKSPACE/005-add-ppolicy-technical.ldif
    cp -f $WORKSPACE/005-add-ppolicy-technical.ldif.docker-init $LDIF_FILE
    sed -i "s|LDAP_OLC_SUFFIX|${LDAP_OLC_SUFFIX}|g" $LDIF_FILE
    sed -i "s|LDAP_TECHNICAL_USER_CN|${LDAP_TECHNICAL_USER_CN}|g" $LDIF_FILE
    ldapmodify -Y EXTERNAL -H ldapi:/// -f $LDIF_FILE

    touch $LDAP_INIT_FLAG_FILE
    SLAPD_PID=`cat /var/run/slapd/slapd.pid`
    kill $SLAPD_PID
    echo "Applay init scripts END"
}


DIR=/var/lib/ldap
if [ "$(ls -A $LDAP_INIT_FLAG_FILE)" ]; then
    echo "Database is ready."
else
    echo "Init database..."
    initDatabase
fi

# Debugging Levels
# +=======+=================+===========================================================+
# | Level |    Keyword      | Description                                               |
# +=======+=================+===========================================================+
# | -1    | any             | enable all debugging                                      |
# | 0     |                 | no debugging                                              |
# | 1     | (0x1 trace)     | trace function calls                                      |
# | 2     | (0x2 packets)   | debug packet handling                                     |
# | 4     | (0x4 args)      | heavy trace debugging                                     |
# | 8     | (0x8 conns)     | connection management                                     |
# | 16    | (0x10 BER)      | print out packets sent and received                       |
# | 32    | (0x20 filter)   | search filter processing                                  |
# | 64    | (0x40 config)   | configuration processing                                  |
# | 128   | (0x80 ACL)      | access control list processing                            |
# | 256   | (0x100 stats)   | stats log connections/operations/result                   |
# | 512   | (0x200 stats2)  | stats log entries sent                                    |
# | 1024  | (0x400 shell)   | print communication with shell backends                   |
# | 2048  | (0x800 parse)   | print entry parsing debugging                             |
# | 16384 | (0x4000 sync)   | syncrepl consumer processing                              |
# | 32768 | (0x8000 none)   | only messages that get logged whatever log level is set   |
# +=======+=================+===========================================================+

export LOG_FILE=/var/log/slapd.log
touch $LOG_FILE
echo "Starting LDAP deamon..."
/usr/sbin/slapd -u openldap -g openldap -d $SERVER_DEBUG -h "$SLAPD_URLS" -F $SLAPD_OPTIONS >> $LOG_FILE 2>&1 &
SLAPD_RUN_PID=$!
tail -f $LOG_FILE &
TAIL_PID=$!

# Skrypt jest PID 1 kontenera, a powloka jako PID 1 ignoruje SIGTERM, jesli nie ma trap. Bez tego kubelet/docker po
# terminationGracePeriodSeconds konczyl kontener przez SIGKILL, bez czystego zamkniecia slapd (baza LMDB/MDB).
stopServer() {
    echo "SIGTERM: zamykam slapd..."
    kill -TERM $SLAPD_RUN_PID 2>/dev/null
    wait $SLAPD_RUN_PID 2>/dev/null
    kill $TAIL_PID 2>/dev/null
    exit 0
}
trap stopServer TERM INT
# trap w bashu dziala dopiero po zakonczeniu polecenia pierwszoplanowego, dlatego wait na procesie w tle
wait $SLAPD_RUN_PID
STATUS=$?
kill $TAIL_PID 2>/dev/null
exit $STATUS
#exec /usr/sbin/slapd -u openldap -g openldap -d $SERVER_DEBUG -h "$SLAPD_URLS" -F $SLAPD_OPTIONS
