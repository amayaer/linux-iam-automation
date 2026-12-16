#!/bin/bash

if [ "$(id -u)" -ne 0 ]; then
    echo "This script must be run as root."
    exit 1
fi

findings=0 
count=0 
groups=("wheel" "admins" "helpdesk" "deployers")

report_result() {
  if [[ -z "$*" ]]; then
      echo "No findings"
  else
      for item in "$@"; do
         if  [[ -n "$item" ]]; then
             echo "$item"
             ((count++))
         fi
      done
      findings=$((findings + count))
  fi
}

print_header() {
   local title="$1"
   printf "\n=====================================\n"
   printf "%s\n" "$title"
   printf "=====================================\n"
}

print_header "UID 0 accounts"
uid0=$(awk -F: '$3 == 0 && $1 != "root" { print $1 }' /etc/passwd)
report_result "${uid0[@]}"

print_header "Locked accounts"
users=$(awk -F: '$3 >= 1000 && $3 < 65534 { print $1 }' /etc/passwd)
locked=""

while read -r username; do
  userlk=$(passwd -S "$username" | awk '$2 == "LK" { print $1 }')
  locked+="$userlk"
done <<< "$users"
report_result "${locked[@]}"

print_header "Empty password accounts" 
while read -r username; do
  check=$(getent shadow "$username" | awk -F: '$2 == "" { print $1 }')
  empty+=("$check")
done <<< "$users" 
report_result "${empty[@]}"

print_header "Account aging"
today=$(($(date +%s) / 86400))
while read -r username; do
  expiration=$(sudo getent shadow "$username" | cut -d: -f8) 
  if [[ -z "$expiration" ]]; then
      echo "$username has no expiration date."
      ((findings++))
  elif (( expiration <= today )); then
      echo "$username account is expired."
      ((findings++))
  else
      echo "$username account is active."
  fi
done <<< "$users"

print_header "Privileged group members"  
for group in "${groups[@]}"; do
  members=$(getent group "$group" | cut -d: -f4)
  echo "$group: $members" 
done

print_summary() {
  printf "\n======================================\n"
  printf "Summary"
  printf "\n======================================\n\n"
  echo "$findings total findings"
}

print_summary


