$server = 'debian@10.50.10.10'
$key = "$private\skud-debian"

ssh.exe -F $sshConfig -i $key $server 'umask 077 && mkdir -p skud/infra skud/services skud/tls'
scp.exe -F $sshConfig -i $key -r "$lab\infra\ansible" "$lab\infra\docker" "$($server):skud/infra/"
scp.exe -F $sshConfig -i $key -r "$lab\mobile" "$($server):skud/"
scp.exe -F $sshConfig -i $key -r "$lab\services\access" "$($server):skud/services/"
scp.exe -F $sshConfig -i $key "$certs\server.key" "$certs\server.crt" "$certs\ca.crt" "$certs\phone.key" "$certs\phone.crt" "$($server):skud/tls/"
ssh.exe -F $sshConfig -i $key $server 'cd skud/infra/ansible && sed -i "s/\r$//" install.sh && sh install.sh'
