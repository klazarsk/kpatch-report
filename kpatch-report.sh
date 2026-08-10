#!/bin/bash

dbgEcho="true"

fnDebug()
{
    dbgEcho="echo";
    dbgSleep="sleep";
}

strOs="$(sed -n '/^NAME=/ { s/^NAME="\(.*\)"/\1/; h; }; /^VERSION_ID=/ { s/^VERSION_ID="\(.*\)"/\1/; G; s/\(.*\)\n\(.*\)/\2 \1/p; }' /etc/os-release)"

echo "List of kpatch-supported kernels and kpatches for ${strOs}:"

case $1 in
  -D | --debug )  fnDebug
  ;;
  -o | --output ) shift;
    fileOutput="${1}"
  ;;
esac ;

if [ ! -z "${fileOutput}" ];
then
  exec 3>&1;
  exec > >(tee "${fileOutput}");
fi;
  
for kernel in $(dnf repoquery kpatch-patch* 2>/dev/null | sed -E 's/(.*-[0-9].*[0-9])-[0-9]*:.*/\1/g ; s/\./_/g' | sort -u | sed -e 's/_/\./g ; s/kpatch-patch-//g'); 
do 
  echo -e "\n--- Kpatches for Kernel version ${kernel} ---"; 
  $dbgEcho -e "\t\t(querying for kpatch-patch-${kernel//./_}* )" ; 
  for kpatch in $(dnf repoquery kpatch-patch-${kernel//./_}* 2>/dev/null | grep kpatch);
  do 
    $dbgEcho -e "\n1" ;
    echo -en "${kpatch},$(dnf repoquery --queryformat $'%{name}:%{version},%{buildtime}' ${kpatch} 2>/dev/null | sed '/.*Subscription/d; s/[0-9][0-9]:[0-9][0-9]//')";
    $dbgEcho -e "\n2" ;
    echo -en "$(dnf repoquery --changelog "${kpatch}" 2>/dev/null | grep -o -E "CVE-[0-9]{4}-[0-9]+" | sort -u | tr '\n' ';')";
  echo; 
  done;
done 

if [ ! -z "${fileOutput}" ];
then
  1>&3 3>&- ;
fi;
