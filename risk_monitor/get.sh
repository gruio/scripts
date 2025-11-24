#!/bin/bash
host="http://127.1:7555"

if [ $# -gt 0 ]; then
    if [ "$1" == "oper_all" ]; then
        for i in $(./get.sh | grep '^oper_'); do
            echo "=== Fetching $i ==="
            curl --location --request GET "${host}/show/sketch/${i}"
            echo
        done
    else
        echo $host
        curl --location --request GET "${host}/show/sketch/$@"
    fi
else
    cat <<EOF
white_ip
white_url
white_file
white_email

label_md5
label_sens
label_combination
label_class

business_system
import_business

oper_abroad
oper_class
oper_file_size
oper_file_type
oper_ip
oper_proto
oper_regu
oper_sens_cnt
oper_time
oper_url

risk
app_stat
EOF
fi
