#!/bin/bash
#
# Kernel-Kpatch Support Report Generator
# Red Hat, LLC
# Author: Kimberly Lazarski klazarsk@redhat.com
#

unset optWiki;
dbgEcho="true"
strOs="$(sed -n '/^NAME=/ { s/^NAME="\(.*\)"/\1/; s/^NAME=\(.*\)/\1/; h; }; /^VERSION_ID=/ { s/^VERSION_ID="\(.*\)"/\1/; s/^VERSION_ID=\(.*\)/\1/; G; s/\(.*\)\n\(.*\)/\2 \1/p; }' /etc/os-release)"
#strOs="$(sed -n '/^NAME=/ { s/^NAME="\(.*\)"/\1/; h; }; /^VERSION_ID=/ { s/^VERSION_ID="\(.*\)"/\1/; G; s/\(.*\)\n\(.*\)/\2 \1/p; }' /etc/os-release)"

fileOutput="${strOs// /_}.txt"
#########################
#
# Setting formatting tags
otagBold="\e[1m";
ctag="\e[0m";
otagRed='\e[0;31m';
otagRevRed='\e[0;101m';
otagUline="\e[4m";
otagItal="\e[3m";
#########################

fnDebug()
{
    dbgEcho="echo";
    dbgSleep="sleep";
}

fnHelp() {
cat > /dev/stdout <<-EOF
kpatch-report.sh

This utility is designed to query the repository for all kpatches, and identify the kernels they support. 

WARNING: This utility does not break out all of the individual kernel versions; that will be fixed later. 

Usage: 

kpatch-report.sh --output [filename]

 -o [filename], --output [filename]
                Direct the output to the specified filename 

 -w, --wiki
                Generate tables in Confluence wiki markup format.

 -d, --debug
                Generate some debug output

 -h, --help
                Display this screen
EOF
exit 0;
}



case $1 in
  -c | --confluence ) optConfluence=1
  ;;
  -x | --exclude ) shift;
    dtExclude="${1}"
  ;;
  -o | --output ) shift;
    fileOutput="${1}"
  ;;
  -h | --help )
    fnHelp;
  ;;
  -D | --debug )  fnDebug
  ;;
esac ;

if [ ! -z "${fileOutput}" ];
then
  exec 3>&1;
  exec > >(tee "${fileOutput}");
fi;


echo "List of kpatch-supported kernels and kpatches for ${strOs}:"


for kernel in $(dnf repoquery kpatch-patch* 2>/dev/null | sed -E 's/(.*-[0-9].*[0-9])-[0-9]*:.*/\1/g ; s/\./_/g' | sort -u | sed -e 's/_/\./g ; s/kpatch-patch-//g' | sort -V);
do
  if [[ ! "${kernel}" =~ "-[0-9]+$" ]]; then
      kernel="${kernel}-"
  fi
  echo -e "\n--- Kpatches for Kernel version ${kernel%-} ---";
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


if [[ ${optConfluence} -eq 1 ]];
then
  sed -i -Ee 's/[ ]?---[ ]?/||/g; s/^(k)/|\1/g; s/([0-9]{4}-[0-9]{2}-[0-9]{2}) /\1|/g ; s/,/|/g; s/([0-9])\s*$/\1|/g; s/;$/|/g; s/;/, /g;' "${fileOutput}";
else
  exit;
fi


