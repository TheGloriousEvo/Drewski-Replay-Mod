using System;
using System.Collections.Generic;
using System.Linq;

namespace Bellum {
public sealed partial class MissionExporter {
    static object BuildTracks(object[] original, object[] encoded, object[] vectors) {
        var events = Arr(encoded[3]);
        var other = new List<object>();
        var groups = new Dictionary<int,List<int>>();
        for(int i=0;i<events.Length;i++) {
            var row=Arr(events[i]);
            if(Str(row[0])!="m") { other.Add(new object[]{i,Arr(original[3])[i]}); continue; }
            int actor=Convert.ToInt32(row[2]);
            List<int> indices;
            if(!groups.TryGetValue(actor,out indices)) groups[actor]=indices=new List<int>();
            indices.Add(i);
        }
        var tracks=new List<object>();
        foreach(var entry in groups) {
            var runs=new List<object>();
            var indices=entry.Value;
            for(int begin=0;begin<indices.Count;) {
                var first=Arr(events[indices[begin]]);
                var template=(object[])first.Clone();
                template[1]=0;
                int end=begin+1;
                while(end<indices.Count && end-begin<32 && Arr(events[indices[end]]).Length==first.Length) end++;
                var changing=new List<int>();
                for(int col=3;col<first.Length;col++) {
                    for(int i=begin+1;i<end;i++) {
                        var value=Arr(events[indices[i]])[col];
                        if(System.Collections.StructuralComparisons.StructuralEqualityComparer.Equals(first[col],value)) continue;
                        changing.Add(col); template[col]=new object[0]; break;
                    }
                }
                var samples=new List<object>();
                for(int i=begin;i<end;i++) {
                    var row=Arr(events[indices[i]]);
                    var sample=new List<object>{indices[i],Num(row[1])-Num(original[0])};
                    foreach(int col in changing) sample.Add(row[col]);
                    samples.Add(sample.ToArray());
                }
                runs.Add(new object[]{template,changing.Cast<object>().ToArray(),samples.ToArray()});
                begin=end;
            }
            tracks.Add(new object[]{entry.Key,runs.ToArray()});
        }
        return new object[]{"BT83",vectors,original[0],original[1],original[2],events.Length,other.ToArray(),tracks.ToArray(),original[4]};
    }
}}
