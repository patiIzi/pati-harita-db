# Spatial index benchmark sonuçları

Ortam: SQL Server 2022, 1.000.000 sahte adres (Elazığ sınırları içinde), 20 farklı merkez noktasının ortalaması.

| Yarıçap | İndeksiz (ms) | İndeksli (ms) | Hızlanma |
|---|---|---|---|
| 1 km | 896,7 | 5,9 | 152 kat |
| 2 km | 901,5 | 13,6 | 66 kat |
| 5 km | 917,6 | 46,3 | 20 kat |
| 10 km | 910,7 | 148,9 | 6 kat |

İndeks sonucu değiştirmedi, iki yöntem de aynı satır sayısını döndürdü.
Uygulamada kullanılan 1-5 km aralığında kazanç 20-152 kattır.
