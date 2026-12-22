"""Dictionary IPA (Oxford style) -> the phoneme spelling the voice model reads."""
import re
V='aeiouɑɒɔəɛɜʌʊɪæɐɚᵻ'
def conv(ipa,acc):
    s=re.split(r'[,;]| or ',ipa)[0].strip(' /')
    s=s.replace('ɒ̃','ɒn').replace('æ̃','an').replace('ɡ','ɡ').replace('g','ɡ').replace('l̩','əl').replace('n̩','ən').replace('.','').replace('x','k')
    # linking r: silent at the end, sounded before a vowel
    s=re.sub(rf'\(r\)(?=[ˈˌ ]*[{V}])','r',s).replace('(r)','').replace('(','').replace(')','')
    # syllabic l, n, m
    s=re.sub(r'(?<=[bdfɡkpstvzʃʒθðmn])l(?=$|[ \-]|[bdfɡkpstvzʃʒθðmnhw])','əl',s)
    s=re.sub(r'(?<=[bdfɡkpstvzʃʒθð])n(?=$|[ \-]|[bdfɡkpstvzʃʒθðlhw])','ən',s)
    s=re.sub(r'(?<=[zð])m(?=$|[ \-])','əm',s)
    s=re.sub(r'e(?![ɪə])','ɛ',s)
    if acc=='uk': s=re.sub('(?<![eaɔ])ɪə','iə',s.replace('æ','a'))
    else:
        s=re.sub(rf'ər(?![ˈˌ]?[{V}])','ɚ',s); s=re.sub(rf'ər(?=[{V}])','ɚɹ',s); s=re.sub(rf'ɜːr(?![{V}])','ɜː',s)
        s=re.sub(rf'(?<=[{V}ːr])[t](?=[{V}])','ɾ',s)
    s=s.replace('r','ɹ')
    words=[]
    for w in s.split(' '):
        # the model wants the stress mark right before the vowel
        w=re.sub(rf'([ˈˌ])([^{V}ˈˌ]+)(?=[{V}])',r'\2\1',w)
        if 'ˈ' not in w and 'ˌ' not in w and ' ' not in s: w=re.sub(rf'(?=[{V}])','ˈ',w,count=1)
        words.append(w)
    return ' '.join(words).replace('-',' ')
if __name__=='__main__':
    for i,a in (('/ˌkɒnʃiˈenʃəs/','uk'),('/ˈnæsnt/','uk'),('/rɪˈkɔːl/','us'),('/ˈmetlɜːrdʒi/','us'),('/ˌkɑːnəˈsɜːr/','us'),('/pɑːz/','uk'),('/ˈwɪslbloʊər/','us'),('/ˌweərˈæz/','uk'),('/ˈkrɪtɪkl/','us'),('/rɪˈsɔːs kɜːs/','uk'),('/ˈwɔːtər/','us'),('/ˈθreʃhoʊld/','us'),('/ˈlɪtrətʃər/','us')): print(i,a,conv(i,a))
