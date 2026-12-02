# ==============================================================================
# Atelier 01, exercice 2 : lance (ou redémarre) l'instance EC2 « bootstrap »
# depuis votre poste Windows, SANS RIEN INSTALLER.
#
# N'utilise que des outils intégrés à Windows 10/11 : PowerShell, curl.exe
# (appels signés à l'API AWS, option --aws-sigv4), ssh et ssh-keygen.
# Les identifiants sont lus dans le fichier ~/.aws/credentials (profil
# [default]), où vous avez enregistré le bloc du Learner Lab
# (AWS Details > AWS CLI > Show). Aucune saisie dans le terminal.
#
#   irm https://raw.githubusercontent.com/Rym28/Formation-Kubernetes---Doussou/main/labs/01-Installation-Cluster/scripts/launch-bootstrap.ps1 | iex
#
# Fin de formation (après « ssh bootstrap cluster-destroy -y ») :
#   & ([scriptblock]::Create((irm https://raw.githubusercontent.com/Rym28/Formation-Kubernetes---Doussou/main/labs/01-Installation-Cluster/scripts/launch-bootstrap.ps1))) -Destroy
#
# « Usine » (prépare aussi l'environnement de l'Atelier 06) : même commande, avec -Lab 06
#
# Relançable : si « bootstrap » existe déjà, elle est redémarrée au lieu
# d'être recréée. C'est la commande du matin.
# ==============================================================================
param(
  [switch]$Destroy,
  [switch]$ToolsOnly,
  [string]$Lab = '',
  [string]$Type = 't3.large',
  [ValidateSet('us-east-1', 'us-west-2')][string]$Region = 'us-east-1'
)
$ErrorActionPreference = 'Continue'

$Name = 'bootstrap'
$SgName = 'bootstrap-sg'
$ProjectTag = 'Kubernetes-Bootstrap'
$InstanceProfile = 'LabInstanceProfile'
$RepoUrl = 'https://github.com/Rym28/Formation-Kubernetes---Doussou.git'
$InstallScript = '/home/ubuntu/formation/labs/01-Installation-Cluster/scripts/bootstrap-ec2.sh'
$CredFile = if ($env:AWS_SHARED_CREDENTIALS_FILE) { $env:AWS_SHARED_CREDENTIALS_FILE } else { Join-Path $HOME '.aws\credentials' }
$SshDir = Join-Path $HOME '.ssh'
$Key = Join-Path $SshDir 'bootstrap_ed25519'
$KnownHosts = Join-Path $SshDir 'known_hosts_bootstrap'
$SshConfig = Join-Path $SshDir 'config'
$Curl = Join-Path $env:SystemRoot 'System32\curl.exe'
$Utf8 = New-Object System.Text.UTF8Encoding $false

function Write-Step([string]$n, [string]$msg) { Write-Host "`n==> [$n/6] $msg" -ForegroundColor Cyan }
function Write-Ok([string]$msg) { Write-Host "   $msg" -ForegroundColor Green }
# Pas de « exit » : lancé par « irm | iex », il fermerait la fenêtre PowerShell
function Stop-Script([string]$msg) { throw $msg }

# ------------------------------------------------------------------------------
# Appels signés à l'API AWS avec curl.exe
# ------------------------------------------------------------------------------
$script:Cred = $null

function Read-Credentials {
  if (-not (Test-Path $CredFile)) { return $null }
  $c = [IO.File]::ReadAllText($CredFile)
  # Seul le profil [default] compte (le fichier peut en contenir d'autres)
  $m = [regex]::Match($c, '(?ms)^\s*\[default\][^\r\n]*\r?\n(.*?)(?=^\s*\[|\z)')
  if ($m.Success) { $c = $m.Groups[1].Value }
  $ak = [regex]::Match($c, '(?im)^\s*aws_access_key_id\s*=\s*(\S+)').Groups[1].Value
  $sk = [regex]::Match($c, '(?im)^\s*aws_secret_access_key\s*=\s*(\S+)').Groups[1].Value
  $tk = [regex]::Match($c, '(?im)^\s*aws_session_token\s*=\s*(\S+)').Groups[1].Value
  if ($ak -and $sk -and $tk) { return @{ Ak = $ak; Sk = $sk; Tk = $tk } }
  return $null
}

function Invoke-Aws([string]$Service, [string[]]$CurlArgs, [string]$Url) {
  $out = & $Curl -s --max-time 60 --aws-sigv4 "aws:amz:${Region}:$Service" `
    --user "$($script:Cred.Ak):$($script:Cred.Sk)" -H "x-amz-security-token: $($script:Cred.Tk)" @CurlArgs $Url
  return ($out -join "`n")
}

# Appel EC2 (API Query) ; renvoie le XML, ou lève une erreur avec le message AWS
function Invoke-Ec2([System.Collections.Specialized.OrderedDictionary]$P, [switch]$NoThrow) {
  $a = @('--data-urlencode', "Version=2016-11-15")
  foreach ($k in $P.Keys) { $a += @('--data-urlencode', "$k=$($P[$k])") }
  $txt = Invoke-Aws 'ec2' $a "https://ec2.$Region.amazonaws.com/"
  if (-not $txt -or $txt -match '<Errors?>|<Response>') {
    $msg = [regex]::Match($txt, '<Message>(.*?)</Message>').Groups[1].Value
    if (-not $msg) { $msg = "réponse vide (réseau ?)" }
    if ($NoThrow) { return $null }
    throw "$($P['Action']) : $msg"
  }
  return [xml]$txt
}

# Appel JSON (SSM, EC2 Instance Connect) : le corps passe par un fichier
function Invoke-AwsJson([string]$Service, [string]$Target, [string]$Json) {
  $f = [IO.Path]::GetTempFileName()
  [IO.File]::WriteAllText($f, $Json, $Utf8)
  try {
    $txt = Invoke-Aws $Service @('-H', "X-Amz-Target: $Target", '-H', 'Content-Type: application/x-amz-json-1.1', '--data-binary', "@$f") "https://$Service.$Region.amazonaws.com/"
  } finally { Remove-Item $f -ErrorAction SilentlyContinue }
  return $txt
}

function Get-XmlValue([xml]$X, [string]$Path) {
  $xp = '//' + ((($Path -split '/') | ForEach-Object { "*[local-name()='$_']" }) -join '/')
  $n = $X.SelectSingleNode($xp)
  if ($n) { return $n.InnerText } else { return '' }
}

function Get-Bootstrap {
  $x = Invoke-Ec2 ([ordered]@{
      'Action' = 'DescribeInstances'
      'Filter.1.Name' = 'tag:Name'; 'Filter.1.Value.1' = $Name
      'Filter.2.Name' = 'tag:Project'; 'Filter.2.Value.1' = $ProjectTag
      'Filter.3.Name' = 'instance-state-name'
      'Filter.3.Value.1' = 'pending'; 'Filter.3.Value.2' = 'running'; 'Filter.3.Value.3' = 'stopping'; 'Filter.3.Value.4' = 'stopped'
    })
  return @{ Id = (Get-XmlValue $x 'instancesSet/item/instanceId'); State = (Get-XmlValue $x 'instancesSet/item/instanceState/name') }
}

function Wait-State([string]$Id, [string]$Wanted) {
  for ($i = 0; $i -lt 90; $i++) {
    # Juste après RunInstances, l'API peut répondre « instance ID does not exist »
    # pendant quelques secondes (cohérence à terme) : on réessaie au lieu d'échouer
    $x = Invoke-Ec2 ([ordered]@{ 'Action' = 'DescribeInstances'; 'InstanceId.1' = $Id }) -NoThrow
    if ($x -and (Get-XmlValue $x 'instancesSet/item/instanceState/name') -eq $Wanted) { return }
    Start-Sleep -Seconds 5
  }
  Stop-Script "$Name n'atteint pas l'état $Wanted après 7 minutes."
}

function Start-Bootstrap {
try {
  if ($Lab -eq '6') { $Lab = '06' }
  if ($Lab -and $Lab -ne '06') { Stop-Script "-Lab : seul l'Atelier 06 est disponible." }
  if ($Lab -and $ToolsOnly) { Stop-Script "-Lab et -ToolsOnly sont incompatibles." }
  # ----------------------------------------------------------------------------
  Write-Step 1 "Outils intégrés à Windows (curl.exe, ssh, ssh-keygen)"
  # ----------------------------------------------------------------------------
  if (-not (Test-Path $Curl)) { Stop-Script "curl.exe introuvable : Windows 10 version 1803 ou plus récente requis." }
  if (-not ((& $Curl --help all) -match 'aws-sigv4')) { Stop-Script "curl.exe trop ancien (option --aws-sigv4 absente) : faites les mises à jour Windows." }
  foreach ($t in 'ssh', 'ssh-keygen') {
    if (-not (Get-Command $t -ErrorAction SilentlyContinue)) {
      Stop-Script "$t introuvable : Paramètres > Applications > Fonctionnalités facultatives > ajoutez « Client OpenSSH »."
    }
  }
  Write-Ok "OK"

  # ----------------------------------------------------------------------------
  Write-Step 2 "Identifiants du Learner Lab (région $Region)"
  # ----------------------------------------------------------------------------
  $script:Cred = Read-Credentials
  $fix = "Learner Lab démarré (voyant vert) > AWS Details > AWS CLI > Show : copiez le bloc [default]`n" +
         "  dans $CredFile à la place de l'ancien contenu, enregistrez, puis relancez."
  if (-not $script:Cred) { Stop-Script "Identifiants introuvables dans $CredFile (profil [default] avec aws_access_key_id, aws_secret_access_key, aws_session_token).`n  $fix" }
  if (-not (Invoke-Ec2 ([ordered]@{ 'Action' = 'DescribeVpcs'; 'Filter.1.Name' = 'is-default'; 'Filter.1.Value.1' = 'true' }) -NoThrow)) {
    Stop-Script "AWS refuse les identifiants de $CredFile (expirés : ils changent à chaque Start Lab).`n  $fix"
  }
  Write-Ok "Identifiants de $CredFile acceptés par AWS."

  $vpc = Get-XmlValue (Invoke-Ec2 ([ordered]@{ 'Action' = 'DescribeVpcs'; 'Filter.1.Name' = 'is-default'; 'Filter.1.Value.1' = 'true' })) 'vpcSet/item/vpcId'
  if (-not $vpc) { Stop-Script "Aucun VPC par défaut dans $Region." }
  $sg = Get-XmlValue (Invoke-Ec2 ([ordered]@{ 'Action' = 'DescribeSecurityGroups'; 'Filter.1.Name' = 'group-name'; 'Filter.1.Value.1' = $SgName; 'Filter.2.Name' = 'vpc-id'; 'Filter.2.Value.1' = $vpc })) 'securityGroupInfo/item/groupId'
  $alloc = Get-XmlValue (Invoke-Ec2 ([ordered]@{ 'Action' = 'DescribeAddresses'; 'Filter.1.Name' = 'tag:Name'; 'Filter.1.Value.1' = $Name; 'Filter.2.Name' = 'tag:Project'; 'Filter.2.Value.1' = $ProjectTag })) 'addressesSet/item/allocationId'
  $b = Get-Bootstrap

  # ----------------------------------------------------------------------------
  # Suppression (fin de formation)
  # ----------------------------------------------------------------------------
  if ($Destroy) {
    Write-Host "`nATTENTION : l'état Terraform du cluster est sur le disque de bootstrap." -ForegroundColor Yellow
    Write-Host "Lancez d'abord « ssh bootstrap cluster-destroy -y », sinon les 3 noeuds devront être supprimés à la main." -ForegroundColor Yellow
    if ($b.Id) {
      Write-Step 3 "Résiliation de $Name ($($b.Id))"
      Invoke-Ec2 ([ordered]@{ 'Action' = 'TerminateInstances'; 'InstanceId.1' = $b.Id }) | Out-Null
      Wait-State $b.Id 'terminated'
    }
    if ($alloc) {
      Write-Step 4 "Libération de l'Elastic IP"
      Invoke-Ec2 ([ordered]@{ 'Action' = 'ReleaseAddress'; 'AllocationId' = $alloc }) | Out-Null
    }
    if ($sg) {
      Write-Step 5 "Suppression du groupe de sécurité $SgName"
      Invoke-Ec2 ([ordered]@{ 'Action' = 'DeleteSecurityGroup'; 'GroupId' = $sg }) | Out-Null
    }
    Remove-Item $KnownHosts -ErrorAction SilentlyContinue
    Write-Ok "bootstrap supprimée."
    return
  }

  $created = $false
  if ($b.Id) {
    # --------------------------------------------------------------------------
    Write-Step 3 "bootstrap existe déjà ($($b.Id), $($b.State)) : redémarrage"
    # --------------------------------------------------------------------------
    if ($b.State -eq 'stopping') { Wait-State $b.Id 'stopped'; $b.State = 'stopped' }
    if ($b.State -eq 'stopped') { Invoke-Ec2 ([ordered]@{ 'Action' = 'StartInstances'; 'InstanceId.1' = $b.Id }) | Out-Null }
    $id = $b.Id
  } else {
    # --------------------------------------------------------------------------
    Write-Step 3 "Lancement de $Name ($Type, Ubuntu 24.04, 30 Gio, rôle $InstanceProfile)"
    # --------------------------------------------------------------------------
    if (-not $sg) {
      $sg = Get-XmlValue (Invoke-Ec2 ([ordered]@{
            'Action' = 'CreateSecurityGroup'; 'GroupName' = $SgName; 'VpcId' = $vpc
            'GroupDescription' = 'Poste bootstrap de la formation Kubernetes (SSH)'
            'TagSpecification.1.ResourceType' = 'security-group'
            'TagSpecification.1.Tag.1.Key' = 'Name'; 'TagSpecification.1.Tag.1.Value' = $SgName
            'TagSpecification.1.Tag.2.Key' = 'Project'; 'TagSpecification.1.Tag.2.Value' = $ProjectTag
          })) 'groupId'
      Invoke-Ec2 ([ordered]@{
          'Action' = 'AuthorizeSecurityGroupIngress'; 'GroupId' = $sg
          'IpPermissions.1.IpProtocol' = 'tcp'; 'IpPermissions.1.FromPort' = '22'; 'IpPermissions.1.ToPort' = '22'
          'IpPermissions.1.IpRanges.1.CidrIp' = '0.0.0.0/0'
        }) | Out-Null
      Write-Ok "Groupe de sécurité $SgName créé ($sg)."
    }
    $ssm = Invoke-AwsJson 'ssm' 'AmazonSSM.GetParameter' '{"Name":"/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id"}'
    $ami = [regex]::Match($ssm, '"Value":"(ami-[0-9a-f]+)"').Groups[1].Value
    if (-not $ami) { Stop-Script "Image Ubuntu 24.04 introuvable : $ssm" }

    $auto = if ($ToolsOnly) { 0 } else { 1 }
    $userData = "#!/bin/bash`ngit clone --depth 1 $RepoUrl /home/ubuntu/formation`nAUTO_CREATE_CLUSTER=$auto PREPARE_LAB=$Lab bash $InstallScript`n"
    $x = Invoke-Ec2 ([ordered]@{
        'Action' = 'RunInstances'; 'ImageId' = $ami; 'InstanceType' = $Type; 'MinCount' = '1'; 'MaxCount' = '1'
        'SecurityGroupId.1' = $sg; 'IamInstanceProfile.Name' = $InstanceProfile
        'BlockDeviceMapping.1.DeviceName' = '/dev/sda1'
        'BlockDeviceMapping.1.Ebs.VolumeSize' = '30'; 'BlockDeviceMapping.1.Ebs.VolumeType' = 'gp3'
        'BlockDeviceMapping.1.Ebs.DeleteOnTermination' = 'true'
        'MetadataOptions.HttpTokens' = 'required'; 'MetadataOptions.HttpEndpoint' = 'enabled'
        'UserData' = [Convert]::ToBase64String($Utf8.GetBytes($userData))
        'TagSpecification.1.ResourceType' = 'instance'
        'TagSpecification.1.Tag.1.Key' = 'Name'; 'TagSpecification.1.Tag.1.Value' = $Name
        'TagSpecification.1.Tag.2.Key' = 'Project'; 'TagSpecification.1.Tag.2.Value' = $ProjectTag
      })
    $id = Get-XmlValue $x 'instancesSet/item/instanceId'
    $created = $true
    Remove-Item $KnownHosts -ErrorAction SilentlyContinue
  }

  # ----------------------------------------------------------------------------
  Write-Step 4 "Attente de l'état running et adresse IP fixe (Elastic IP)"
  # ----------------------------------------------------------------------------
  Wait-State $id 'running'
  if (-not $alloc) {
    $alloc = Get-XmlValue (Invoke-Ec2 ([ordered]@{
          'Action' = 'AllocateAddress'; 'Domain' = 'vpc'
          'TagSpecification.1.ResourceType' = 'elastic-ip'
          'TagSpecification.1.Tag.1.Key' = 'Name'; 'TagSpecification.1.Tag.1.Value' = $Name
          'TagSpecification.1.Tag.2.Key' = 'Project'; 'TagSpecification.1.Tag.2.Value' = $ProjectTag
        })) 'allocationId'
  }
  Invoke-Ec2 ([ordered]@{ 'Action' = 'AssociateAddress'; 'AllocationId' = $alloc; 'InstanceId' = $id; 'AllowReassociation' = 'true' }) | Out-Null
  $ip = Get-XmlValue (Invoke-Ec2 ([ordered]@{ 'Action' = 'DescribeAddresses'; 'AllocationId.1' = $alloc })) 'addressesSet/item/publicIp'
  Write-Ok "$Name en marche : $id ($ip, adresse fixe)"

  # ----------------------------------------------------------------------------
  Write-Step 5 "Clé SSH de votre poste et raccourci « ssh bootstrap »"
  # ----------------------------------------------------------------------------
  New-Item -ItemType Directory -Force $SshDir | Out-Null
  if (-not (Test-Path $Key)) {
    & ssh-keygen -q -t ed25519 -N '""' -C formation-bootstrap -f $Key
    if (-not (Test-Path "$Key.pub")) { Stop-Script "ssh-keygen n'a pas créé la clé $Key." }
  }
  $pub = ([IO.File]::ReadAllText("$Key.pub")).Trim()

  # Bloc « Host bootstrap » de ~/.ssh/config (remplacé s'il existe déjà)
  $keep = @()
  if (Test-Path $SshConfig) {
    $skip = $false
    foreach ($l in [IO.File]::ReadAllLines($SshConfig)) {
      if ($l -match '^\s*Host\s') { $skip = ($l -match '^\s*Host\s+bootstrap\s*$') }
      if (-not $skip) { $keep += $l }
    }
  }
  $block = @('Host bootstrap', "  HostName $ip", '  User ubuntu', '  IdentityFile ~/.ssh/bootstrap_ed25519',
    '  UserKnownHostsFile ~/.ssh/known_hosts_bootstrap', '  StrictHostKeyChecking accept-new',
    '  ServerAliveInterval 30', '  LogLevel ERROR')
  $keep = @($keep | Where-Object { $_.Trim() -ne '' })
  if ($keep.Count -gt 0) { $keep += '' }
  [IO.File]::WriteAllText($SshConfig, ((@($keep) + $block) -join "`n") + "`n", $Utf8)

  # La clé est poussée (60 s) par EC2 Instance Connect, puis autorisée durablement
  $json = '{"InstanceId":"' + $id + '","InstanceOSUser":"ubuntu","SSHPublicKey":"' + $pub + '"}'
  $authorize = "grep -qxF '$pub' ~/.ssh/authorized_keys 2>/dev/null || echo '$pub' >> ~/.ssh/authorized_keys"
  $ready = $false
  for ($i = 1; $i -le 36; $i++) {
    $r = Invoke-AwsJson 'ec2-instance-connect' 'AWSEC2InstanceConnectService.SendSSHPublicKey' $json
    if ($r -match '"Success":true') {
      & ssh -o BatchMode=yes -o ConnectTimeout=5 bootstrap $authorize 2>$null
      if ($LASTEXITCODE -eq 0) { $ready = $true; break }
    }
    if ($i -eq 1) { Write-Host "   Attente de SSH sur $Name ($ip)..." }
    Start-Sleep -Seconds 5
  }
  if (-not $ready) { Stop-Script "$Name ($ip) ne répond pas en SSH : le port 22 sortant est-il filtré par votre réseau ?" }
  Write-Ok "« ssh bootstrap » fonctionne depuis votre poste."
} catch {
  Write-Host "`nERREUR : $($_.Exception.Message)" -ForegroundColor Red
  return
}

# ------------------------------------------------------------------------------
Write-Step 6 "Suite"
# ------------------------------------------------------------------------------
Write-Host ""
Write-Host "Tout se pilote depuis votre terminal avec ssh :"
Write-Host "  ssh bootstrap                       terminal sur bootstrap (sortie : exit)"
Write-Host "  ssh bootstrap kubectl get nodes     une commande, sans ouvrir de terminal"
Write-Host ""
if ($created) {
  if ($ToolsOnly) { Write-Host "Installation des outils en cours (3 min), sans cluster." }
  else { Write-Host "Installation en cours : outils (3 min) puis cluster kubeadm (environ 10 min)." }
  if ($Lab) { Write-Host "Puis préparation de l'Atelier $Lab (environ 5 min)." }
  Write-Host "Suivi du journal ci-dessous ; il s'arrête seul à la fin (Ctrl+C pour le quitter, l'installation continue) :`n"
  & ssh bootstrap "sed -u '/Instance bootstrap pr/q' < <(sudo tail -n +1 -F /var/log/bootstrap-ec2.log 2>/dev/null)"
} else {
  # Dépôt Git de bootstrap (~/formation) : mis à jour à chaque redémarrage
  & ssh -n bootstrap "git -C ~/formation pull --ff-only -q" 2>$null
  if ($LASTEXITCODE -eq 0) { Write-Host "   Dépôt ~/formation de bootstrap mis à jour (git pull)." -ForegroundColor Green }
  else { Write-Host "   Dépôt ~/formation non mis à jour (modifications locales ?) : ssh bootstrap `"cd ~/formation && git status`"" }
  # Commande lab-prepare : ajoutée aux instances créées avant son introduction
  & ssh -n bootstrap "sudo bash ~/formation/labs/01-Installation-Cluster/scripts/lab-prepare.sh --install" 2>$null
  if ($Lab) {
    & ssh -n bootstrap "cluster-create $Region && lab-prepare $Lab"
    if ($LASTEXITCODE -ne 0) { Write-Host "Préparation de l'Atelier $Lab interrompue : relancez « ssh bootstrap lab-prepare $Lab »." -ForegroundColor Red }
  } else { Write-Host "Redémarrez le cluster : ssh bootstrap cluster-create" }
}
}

Start-Bootstrap
