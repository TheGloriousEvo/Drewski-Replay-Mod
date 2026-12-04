using System;
using System.Collections.Generic;
using System.Web.Script.Serialization;

namespace Bellum {
    // Recorder arrays mostly contain signed 32-bit integers and short tags.
    // Delegate the full JSON grammar, overflow and malformed input to the same
    // framework reader used by earlier converters.
    internal static class FastReplayJson {
        public static object Read(string text, JavaScriptSerializer json) {
            int index=0;
            object value;
            if(text.Length<=json.MaxJsonLength && TryValue(text,ref index,0,out value) && index==text.Length)
                return value;
            return json.DeserializeObject(text);
        }
        static bool TryValue(string text,ref int i,int depth,out object value) {
            value=null;
            if(i>=text.Length || depth>=60)return false;
            char c=text[i++];
            if(c=='[') {
                if(i<text.Length && text[i]==']'){i++;value=new object[0];return true;}
                var array=new List<object>();
                while(true) {
                    object item;
                    if(!TryValue(text,ref i,depth+1,out item) || i>=text.Length)return false;
                    array.Add(item);
                    char end=text[i++];
                    if(end==']'){value=array.ToArray();return true;}
                    if(end!=',')return false;
                }
            }
            if(c=='"') {
                int start=i;
                while(i<text.Length) {
                    c=text[i++];
                    if(c=='"'){value=text.Substring(start,i-start-1);return true;}
                    if(c=='\\' || c<' ')return false;
                }
                return false;
            }
            if(c=='t' || c=='f') {
                string literal=c=='t'?"true":"false";
                if(i-1+literal.Length>text.Length || String.CompareOrdinal(text,i-1,literal,0,literal.Length)!=0)return false;
                i+=literal.Length-1;value=c=='t';return true;
            }
            int startNumber=i-1;
            bool negative=c=='-';
            if(negative){if(i>=text.Length)return false;c=text[i++];}
            if(c<'0'||c>'9')return false;
            int number=c-'0';
            while(i<text.Length && text[i]>='0' && text[i]<='9'){
                if(number==0 || number>214748363)return false;
                number=number*10+text[i++]-'0';
            }
            if(i<text.Length && text[i]=='.'){
                i++;
                int first=i;
                while(i<text.Length && text[i]>='0' && text[i]<='9')i++;
                decimal fraction;
                if(first==i || !Decimal.TryParse(text.Substring(startNumber,i-startNumber),
                    System.Globalization.NumberStyles.AllowLeadingSign | System.Globalization.NumberStyles.AllowDecimalPoint,
                    System.Globalization.CultureInfo.InvariantCulture,out fraction))return false;
                value=fraction;
            }else value=negative?-number:number;
            return true;
        }
    }
}
