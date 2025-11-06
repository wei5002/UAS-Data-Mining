clear; clc; close all;

% Step 1: Load image dataset
imds = imageDatastore('soil-types', ... % Membuat sebuah datastore gambar dari folder 'soil-types'
    'IncludeSubfolders', true, ...     % Menyertakan semua subfolder di dalam 'soil-types'
    'LabelSource', 'foldernames');     % Secara otomatis memberi label pada gambar berdasarkan nama foldernya

% Step 2: Ekstraksi fitur warna (HSV) dan tekstur (GLCM)
numImages = numel(imds.Files); %numImages memuat jumlah gambar di dataset
features = []; %array kosong untuk menyimpan fitur
labels = []; %array kosong untuk label jenis tanah

% Memulai loop untuk setiap gambar
for i = 1:numImages
    img = readimage(imds, i); % membaca gambar ke i, dimasukkan ke variabel img  

    % Proses HSV
    hsvImg = rgb2hsv(img); %konversi gambar menjadi ruang warna HSV

    % Kemudian mengambil nilai rata dan standar deviasi dari masing masing
    % H, S, dan V (fitur statistik turunan dari HSV)
    % Sehingga total terdapat 6 fitur
    H = hsvImg(:,:,1); S = hsvImg(:,:,2); V = hsvImg(:,:,3); % ambil semua baris (:), ambil semua kolom (:), ambil channel ke (1-2-3)
    hsvFeatures = [mean(H(:)), std(H(:)), ...
                   mean(S(:)), std(S(:)), ...
                   mean(V(:)), std(V(:))];
    
    %GLCM
    grayImg = rgb2gray(img); %konversi gambar ke grayscale
    % Hitung tekstur dengan melihat pasangan piksel dalam 4 arah
    % 0 1 piksel di kanan (0 derajat)
    % -1 1 diagonal kanan atas (45 derajat)
    % -1 0 piksel di atas (90 derajat)
    % -1 -1 diagonal kiri atas (135 derajat)
    glcm = graycomatrix(grayImg, 'Offset', [0 1; -1 1; -1 0; -1 -1]);
    stats = graycoprops(glcm, {'Contrast', 'Correlation', 'Energy', 'Homogeneity'}); % Hitung properti tekstur GLCM (Contrast, Correlation, Energy, Homogeneity) dari matriks glcm.
    
    % Ambil rata-rata dari 4 arah GLCM
    contrast = mean(stats.Contrast); % Rata-rata nilai Contrast dari semua arah.
    correlation = mean(stats.Correlation); % Rata-rata nilai Correlation dari semua arah.
    energy = mean(stats.Energy); % Rata-rata nilai Energy dari semua arah.
    homogeneity = mean(stats.Homogeneity); % Rata-rata nilai Homogeneity dari semua arah.
    glcmFeatures = [contrast, correlation, energy, homogeneity]; % Gabungkan rata-rata properti GLCM menjadi satu array fitur.
    
    % Gabungkan fitur
    totalFeatures = [hsvFeatures, glcmFeatures]; % Menggabungkan fitur HSV dan GLCM menjadi satu array fitur tunggal untuk gambar saat ini.
    features = [features; totalFeatures]; % Menambahkan array 'totalFeatures' (fitur dari gambar saat ini) sebagai baris baru ke array 'features' yang menyimpan semua fitur dari dataset.
    labels = [labels; imds.Labels(i)]; % Menambahkan label dari gambar saat ini ke array 'labels' yang menyimpan semua label.
end

% Step 3: PCA (standarisasi fitur HSV + GLCM)
Z = features - mean(features);        % Kurangi mean tiap fitur
stddev = std(Z);                      % Hitung standar deviasi tiap fitur
Zr = Z ./ stddev;                    % Standardisasi (bagi dengan std dev)

% Matriks kovarians dan eigen decomposition
Zcov = cov(Zr); % Hitung matriks kovarians dari data terstandardisasi (Zr).
[V, D] = eig(Zcov); % Lakukan dekomposisi eigen untuk mendapatkan vektor eigen (V) dan nilai eigen (D).

% Urutkan eigenvalue dan eigenvector dari terbesar ke terkecil
p = size(features, 2); % Jumlah fitur.
m = 1; % Indeks untuk pengurutan.
for i = p:-1:1
    DA_urut(m,m) = D(i,i); % Urutkan eigenvalue menurun.
    VA_urut(:,m) = V(:,i); % Urutkan eigenvector sesuai eigenvalue.
    m = m + 1;
end

% Hitung proporsi varians dan pilih komponen utama yang total 90%
for i = 1:p
    eValue(i,1) = DA_urut(i,i); % Ambil eigenvalue terurut.
end

Total = sum(eValue); % Total varians.
PK = 0; % Kumulatif varians dijelaskan.
komponen = 0; % Jumlah komponen terpilih.
for j = 1:p
    proporsiValue(j,:) = eValue(j,1) / Total; % Proporsi varians per komponen.
    if PK < 0.9 % Jika kumulatif < 90%.
        PK = PK + proporsiValue(j,:); % Tambah kumulatif.
        komponen = komponen + 1; % Tambah komponen terpilih.
    end
end

% Proyeksi data ke ruang PCA
VA_Komponen = VA_urut(:,1:komponen); % Ambil eigenvector komponen terpilih.
W = Zr * VA_Komponen; % Proyeksikan data ke ruang PCA.

% Visualisasi 3D PCA
figure; % Buat jendela gambar baru.
if komponen >= 3
    W3D = W(:,1:3); % Jika ada minimal 3 komponen PCA, ambil 3 komponen pertama untuk visualisasi 3D.
else
    W3D = [W, zeros(size(W,1), 3-komponen)]; % Jika kurang dari 3 komponen, tambahkan kolom nol agar data bisa dipetakan ke 3D.
end

uniqueLabels = unique(labels); % Dapatkan daftar unik label jenis tanah.
colors = lines(length(uniqueLabels)); % Buat set warna berbeda untuk setiap jenis tanah.

hold on; % Izinkan banyak plot di satu gambar.
for i = 1:length(uniqueLabels) % Loop untuk setiap jenis tanah.
    idx = labels == uniqueLabels(i); % Temukan indeks gambar yang termasuk jenis tanah ini.
    scatter3(W3D(idx,1), W3D(idx,2), W3D(idx,3), 36, colors(i,:), 'filled'); % Gambar titik-titik di 3D untuk jenis tanah ini.
end
hold off; % Hentikan penambahan plot.

title('PCA 3D Scatter of Soil Types'); % Atur judul plot.
xlabel('PC1'); % Label sumbu X sebagai Komponen Utama 1.
ylabel('PC2'); % Label sumbu Y sebagai Komponen Utama 2.
zlabel('PC3'); % Label sumbu Z sebagai Komponen Utama 3.
legend(cellstr(uniqueLabels), 'Location', 'bestoutside'); % Tampilkan legenda dengan nama jenis tanah.
grid on; % Aktifkan grid pada plot.
view(45, 25); % Atur sudut pandang 3D agar terlihat miring.

% Step 4: Klasifikasi KNN
cv = cvpartition(labels, 'HoldOut', 0.3); % Bagi data menjadi set training (70%) dan testing (30%).
XTrain = W(training(cv), :); % Ambil fitur untuk data training.
YTrain = labels(training(cv)); % Ambil label untuk data training.
XTest = W(test(cv), :); % Ambil fitur untuk data testing.
YTest = labels(test(cv)); % Ambil label untuk data testing.

knnModel = fitcknn(XTrain, YTrain, 'NumNeighbors', 3); % Buat model KNN dengan 3 tetangga terdekat.
YPred = predict(knnModel, XTest); % Prediksi label untuk data testing.

% Step 5: Evaluasi
confMat = confusionmat(YTest, YPred); % Buat confusion matrix.
akurasi = sum(diag(confMat)) / sum(confMat(:)) * 100; % Hitung akurasi.
fprintf('Akurasi klasifikasi: %.2f%%\n', akurasi); % Tampilkan akurasi.

% Tampilkan confusion matrix sebagai chart
figure; % Buka jendela baru.
cm = confusionchart(YTest, YPred); % Tampilkan confusion matrix dalam bentuk chart.
cm.Title = sprintf('Confusion Matrix'); % Beri judul chart.
