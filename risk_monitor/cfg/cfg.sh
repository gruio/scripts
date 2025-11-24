curl --location --request POST 'http://192.168.10.10:7555/edit' \
    --header 'User-Agent: Apifox/1.0.0 (https://apifox.com)' \
    --header 'Content-Type: application/xml' \
    --data '<edit-config>
    <dscp xmlns="urn:dsap:xml:ns:yang:dscp" nc:operation="merge">
        <import-business-list>
            <import-business>
                <key>200000000</key>
                <name>4A</name>
                <owner>tong</owner>
                <values>
                    <value><![CDATA[https://www.google.com/search?q=lspci+-vvv&oq=lspci+-vvv&gs_lcrp=EgZjaHJvbWUyBggAEEUYOdIBCDY0NjRqMGo3qAIIsAIB&sourceid=chrome&ie=UTF-8]]></value>
                    <value><![CDATA[http://172.16.5.129:8080/]]></value>
                </values>
            </import-business>
            <import-business>
                <key>200000001</key>
                <name>4A</name>
                <owner>tong</owner>
                <values>
                    <value><![CDATA[http://172.16.5.129:8080/]]></value>
                    <value><![CDATA[https://www.google.com/search?q=lspci+-vvv&oq=lspci+-vvv&gs_lcrp=EgZjaHJvbWUyBggAEEUYOdIBCDY0NjRqMGo3qAIIsAIB&sourceid=chrome&ie=UTF-8]]></value>
                </values>
            </import-business>
        </import-business-list>
    </dscp>
</edit-config>'

curl --location --request POST 'http://192.168.10.10:7555/edit' \
    --header 'User-Agent: Apifox/1.0.0 (https://apifox.com)' \
    --header 'Content-Type: application/xml' \
    --data '<edit-config>
    <dscp xmlns="urn:dsap:xml:ns:yang:dscp" nc:operation="merge">
        <business-system-list>
            <business-system>
                <key>200100000</key>
                <!-- 0: ipv4; 1: ipv6 -->
                <ip-type>0</ip-type>
                <!-- 0: range; 1: ckeyr -->
                <range-type>1</range-type>
                <name>4A</name>
                <values>
                    <value>10.10.90.100-10.10.90.142</value>
                </values>
            </business-system>
            <business-system>
                <key>200100001</key>
                <!-- 0: ipv4; 1: ipv6 -->
                <ip-type>0</ip-type>
                <!-- 0: range; 1: ckeyr -->
                <range-type>1</range-type>
                <name>tong</name>
                <values>
                    <value>172.16.2.110-172.16.2.199</value>
                </values>
            </business-system>
        </business-system-list>
    </dscp>
</edit-config>'

curl --location --request POST 'http://192.168.10.10:7555/edit' \
    --header 'User-Agent: Apifox/1.0.0 (https://apifox.com)' \
    --header 'Content-Type: application/xml' \
    --data '<edit-config>
    <dscp xmlns="urn:dsap:xml:ns:yang:dscp" nc:operation="merge">
        <label-sens-list>
            <label-sens>
                <key>300000000</key>
                <!--是否需要提取内容：0不需要；1需要 -->
                <type>0</type>
                <name>身份证号码</name>
                <values>
                    <value>
                        <item><![CDATA[([1-6][1-9]|50)\d{4}(18|19|20)\d{2}((0[1-9])|10|11|12)(([0-2][1-9])|10|20|30|31)\d{3}[0-9Xx]]]></item>
                        <times>1</times>
                    </value>
                    <value>
                        <item><![CDATA[([1-6][1-9]|50)\d{4}(18|19|20)\d{2}((0[1-9])|10|11|12)(([0-2][1-9])|10|20|30|31)\d{3}[0-9Xx]]]></item>
                        <times>1</times>
                    </value>
                </values>
            </label-sens>
            <label-sens>
                <key>300000001</key>
                <!--是否需要提取内容：0不需要；1需要 -->
                <type>0</type>
                <name>手机号码</name>
                <values>
                    <value>
                        <item><![CDATA[1[3-9]\d{9}]]></item>
                        <times>1</times>
                    </value>
                    <value>
                        <item><![CDATA[13\d{9}|14[579]\d{8}|15[012356789]\d{8}|17[0135678]\d{8}|18\d{9}]]></item>
                        <times>1</times>
                    </value>
                </values>
            </label-sens>
        </label-sens-list>
    </dscp>
</edit-config>'

curl --location --request POST 'http://192.168.10.10:7555/edit' \
    --header 'User-Agent: Apifox/1.0.0 (https://apifox.com)' \
    --header 'Content-Type: application/xml' \
    --data '<edit-config>
    <dscp xmlns="urn:dsap:xml:ns:yang:dscp" nc:operation="merge">
        <label-class-list>
            <label-class>
                <key>300100002</key>
                <expr><![CDATA[300000001|30040000]]></expr>
                <alias>自然人身份标识</alias>
                <class>A 用户身份和鉴权信息|A1 用户身份和标识信息|A1-1 自然人身份标识</class>
                <level>第3级</level>
                <industry>中国移动</industry>
            </label-class>
            <label-class>
                <key>300100003</key>
                <expr><![CDATA[300000000]]></expr>
                <alias>网络身份标识</alias>
                <class>A 用户身份和鉴权信息|A1 用户身份和标识信息|A1-2 网络身份标识</class>
                <level>第3级</level>
                <industry>中国移动</industry>
            </label-class>
        </label-class-list>
    </dscp>
</edit-config>'

curl --location --request POST 'http://192.168.10.10:7555/edit' \
    --header 'User-Agent: Apifox/1.0.0 (https://apifox.com)' \
    --header 'Content-Type: application/xml' \
    --data '<edit-config>
    <dscp xmlns="urn:dsap:xml:ns:yang:dscp" nc:operation="merge">
        <oper-abroad-list>
            <oper-abroad>
                <key>400000000</key>
                <value>0</value>
            </oper-abroad>
            <oper-abroad>
                <key>400000001</key>
                <value>1</value>
            </oper-abroad>
        </oper-abroad-list>
    </dscp>
</edit-config>'

curl --location --request POST 'http://192.168.10.10:7555/edit' \
    --header 'User-Agent: Apifox/1.0.0 (https://apifox.com)' \
    --header 'Content-Type: application/xml' \
    --data '<edit-config>
    <dscp xmlns="urn:dsap:xml:ns:yang:dscp" nc:operation="merge">
        <oper-class-list>
            <oper-class>
                <key>400100000</key>
                <value><![CDATA[300100002|300100003]]></value>
            </oper-class>
            <oper-class>
                <key>400100001</key>
                <value><![CDATA[300100002]]></value>
            </oper-class>
        </oper-class-list>
    </dscp>
</edit-config>'

curl --location --request POST 'http://192.168.10.10:7555/edit' \
    --header 'User-Agent: Apifox/1.0.0 (https://apifox.com)' \
    --header 'Content-Type: application/xml' \
    --data '<edit-config>
    <dscp xmlns="urn:dsap:xml:ns:yang:dscp" nc:operation="merge">
        <oper-file-size-list>
            <oper-file-size>
                <key>400200000</key>
                <type>1</type>
                <!-- type:1:大于，2：小于，3：等于,4 大于等于；5小于等于，value:单位需转成字节-->
                <value>100</value>
            </oper-file-size>
            <oper-file-size>
                <key>400200001</key>
                <type>2</type>
                <value>122</value>
            </oper-file-size>
        </oper-file-size-list>
    </dscp>
</edit-config>'

curl --location --request POST 'http://192.168.10.10:7555/edit' \
    --header 'User-Agent: Apifox/1.0.0 (https://apifox.com)' \
    --header 'Content-Type: application/xml' \
    --data '<edit-config>
    <dscp xmlns="urn:dsap:xml:ns:yang:dscp" nc:operation="merge">
        <oper-file-type-list>
            <oper-file-type>
                <key>400300000</key>
                <values>
                    <value>xml</value>
                    <value>json</value>
                    <value>txt</value>
                    <value>word</value>
                </values>
            </oper-file-type>
            <oper-file-type>
                <key>400300001</key>
                <values>
                    <value>json</value>
                    <value>txt</value>
                    <value>word</value>
                    <value>xml</value>
                    <value>pdf</value>
                </values>
            </oper-file-type>
        </oper-file-type-list>
    </dscp>
</edit-config>'

curl --location --request POST 'http://192.168.10.10:7555/edit' \
    --header 'User-Agent: Apifox/1.0.0 (https://apifox.com)' \
    --header 'Content-Type: application/xml' \
    --data '<edit-config>
    <dscp xmlns="urn:dsap:xml:ns:yang:dscp" nc:operation="merge">
        <oper-ip-list>
            <oper-ip>
                <key>400500000</key>
                <!-- 0: ipv4; 1: ipv6 -->
                <ip-type>0</ip-type>
                <!-- 0: range; 1: ckeyr -->
                <range-type>0</range-type>
                <!-- 匹配项：0:源和目的；1：源；2：目的-->
                <match-direc>0</match-direc>
                <values>
                    <value>192.168.1.1</value>
                </values>
            </oper-ip>
            <oper-ip>
                <key>400500001</key>
                <!-- 0: ipv4; 1: ipv6 -->
                <ip-type>0</ip-type>
                <!-- 0: range; 1: ckeyr -->
                <range-type>0</range-type>
                <!-- 匹配项：0:源和目的；1：源；2：目的-->
                <match-direc>0</match-direc>
                <values>
                    <value>192.168.1.20</value>
                </values>
            </oper-ip>
        </oper-ip-list>
    </dscp>
</edit-config>'

curl --location --request POST 'http://192.168.10.10:7555/edit' \
    --header 'User-Agent: Apifox/1.0.0 (https://apifox.com)' \
    --header 'Content-Type: application/xml' \
    --data '<edit-config>
    <dscp xmlns="urn:dsap:xml:ns:yang:dscp" nc:operation="merge">
        <oper-proto-list>
            <oper-proto>
                <key>400600000</key>
                <values>
                    <value>MYSQL</value>
                </values>
            </oper-proto>
            <oper-proto>
                <key>400600001</key>
                <values>
                    <value>MYSQL</value>
                </values>
            </oper-proto>
        </oper-proto-list>
    </dscp>
</edit-config>'

curl --location --request POST 'http://192.168.10.10:7555/edit' \
    --header 'User-Agent: Apifox/1.0.0 (https://apifox.com)' \
    --header 'Content-Type: application/xml' \
    --data '<edit-config>
    <dscp xmlns="urn:dsap:xml:ns:yang:dscp" nc:operation="merge">
        <oper-regu-list>
            <oper-regu>
                <key>400700000</key>
                <name>数据库新增操作异常风险</name>
                <values>
                    <value><![CDATA[insert\sinto\s\w+\svalues\('\'''\''\)]]></value>
                </values>
            </oper-regu>
            <oper-regu>
                <key>400700001</key>
                <name>数据库查询操作异常风险</name>
                <values>
                    <value><![CDATA[select\s+\*\s+from\s*([^\n\r])]]></value>
                </values>
            </oper-regu>
        </oper-regu-list>
    </dscp>
</edit-config>'

curl --location --request POST 'http://192.168.10.10:7555/edit' \
    --header 'User-Agent: Apifox/1.0.0 (https://apifox.com)' \
    --header 'Content-Type: application/xml' \
    --data '<edit-config>
    <dscp xmlns="urn:dsap:xml:ns:yang:dscp" nc:operation="merge">
        <oper-sens-cnt-list>
            <oper-sens-cnt>
                <key>400800000</key>
                <value>50</value>
            </oper-sens-cnt>
            <oper-sens-cnt>
                <key>400800001</key>
                <value>30</value>
            </oper-sens-cnt>
        </oper-sens-cnt-list>
    </dscp>
</edit-config>'

curl --location --request POST 'http://192.168.10.10:7555/edit' \
    --header 'User-Agent: Apifox/1.0.0 (https://apifox.com)' \
    --header 'Content-Type: application/xml' \
    --data '<edit-config>
    <dscp xmlns="urn:dsap:xml:ns:yang:dscp" nc:operation="merge">
        <oper-time-list>
            <oper-time>
                <key>400900000</key>
                <start>20:07:47</start>
                <end>08:07:47</end>
            </oper-time>
            <oper-time>
                <key>400900001</key>
                <start>20:07:47</start>
                <end>08:07:47</end>
            </oper-time>
        </oper-time-list>
    </dscp>
</edit-config>'

curl --location --request POST 'http://192.168.10.10:7555/edit' \
    --header 'User-Agent: Apifox/1.0.0 (https://apifox.com)' \
    --header 'Content-Type: application/xml' \
    --data '<edit-config>
    <dscp xmlns="urn:dsap:xml:ns:yang:dscp" nc:operation="merge">
        <oper-url-list>
            <oper-url>
                <key>401000000</key>
                <values>
                    <value><![CDATA[http://172.16.3.7:8190/zentao/my/]]></value>
                </values>
            </oper-url>
            <oper-url>
                <key>401000001</key>
                <values>
                    <value><![CDATA[http://172.16.5.129:8080/]]></value>
                </values>
            </oper-url>
        </oper-url-list>
    </dscp>
</edit-config>'

curl --location --request POST 'http://192.168.10.10:7555/edit' \
    --header 'User-Agent: Apifox/1.0.0 (https://apifox.com)' \
    --header 'Content-Type: application/xml' \
    --data '<edit-config>
    <dscp xmlns="urn:dsap:xml:ns:yang:dscp" nc:operation="merge">
        <risk-list>
            <risk>
                <key>410000000</key>
                <level>第三级</level>
                <name>dscp接口跨境传输</name>
                <type>dscp接口跨境传输</type>
                <expr><![CDATA[300100002&400800000&400800001]]></expr>
            </risk>
            <risk>
                <key>410000001</key>
                <level>第二级</level>
                <name>敏感数据接口不安全</name>
                <type>敏感数据接口不安全</type>
                <!--算子表达式-->
                <expr><![CDATA[400200000&400300001]]></expr>
            </risk>
            <risk>
                <key>410000003</key>
                <level>第四级</level>
                <name>敏感数据明文传输</name>
                <type>敏感数据明文传输</type>
                <!--算子表达式-->
                <expr><![CDATA[400100000|400100001]]></expr>
            </risk>
            <risk>
                <key>410000004</key>
                <level>第四级</level>
                <name>数据库新增操作异常风险</name>
                <type>数据库新增操作异常风险</type>
                <!--算子表达式-->
                <expr><![CDATA[400700000&400600000]]></expr>
            </risk>

        </risk-list>
    </dscp>
</edit-config>'
