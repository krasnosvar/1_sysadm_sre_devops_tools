#All about Samba
https://smb-conf.ru/rpcclient-command-line-ms-rpc-client.html
#How to get user password expiration date from Active Directory?
http://qaru.site/questions/1622894/how-to-get-user-password-expiration-date-from-active-directory

apt install 
#userinfo AD
#user RID
rpcclient -U domain_user%PASSWD -c "lookupnames -v domain_user" corp.domain.ru | grep -e '[0-9]\{4,9\} ' -o
7664529

#User domain info 
rpcclient -U domain_user%PASSWD -c "queryuser 7664529" corp.domain.ru

