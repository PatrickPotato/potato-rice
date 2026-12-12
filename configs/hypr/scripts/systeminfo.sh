#!/usr/bin/env bash
clear
figlet -f smslant "Sistema"
echo
setsid hyprctl systeminfo
echo
echo "Pulsa Enter para salir"
read
