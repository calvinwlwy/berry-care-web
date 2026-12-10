import './bootstrap';
import Alpine from 'alpinejs';
import Chart from 'chart.js/auto';

window.Alpine = Alpine;
Alpine.start();

const canvas = document.querySelector('#climate-chart');

if (canvas instanceof HTMLCanvasElement) {
    const data = JSON.parse(canvas.dataset.chart ?? '{}');
    const colors = getComputedStyle(document.documentElement);
    const green = colors.getPropertyValue('--color-berry-green').trim();
    const amber = colors.getPropertyValue('--color-berry-amber').trim();
    const crimson = colors.getPropertyValue('--color-berry-crimson').trim();
    const grid = colors.getPropertyValue('--color-berry-border').trim();
    const muted = colors.getPropertyValue('--color-berry-slate-400').trim();

    if (data.labels?.length) new Chart(canvas, {
        type: 'line',
        data: {
            labels: data.labels,
            datasets: [
                {
                    label: 'Kelembapan (%)',
                    data: data.humidity,
                    yAxisID: 'humidity',
                    borderColor: green,
                    backgroundColor: 'rgb(21 128 61 / 7%)',
                    fill: true,
                    tension: 0.38,
                    pointRadius: 0,
                    pointHoverRadius: 4,
                    borderWidth: 2,
                },
                {
                    label: 'Suhu (°C)',
                    data: data.temperature,
                    yAxisID: 'temperature',
                    borderColor: amber,
                    backgroundColor: 'transparent',
                    tension: 0.38,
                    pointRadius: 0,
                    pointHoverRadius: 4,
                    borderWidth: 2,
                },
                {
                    label: 'Ambang kelembapan',
                    data: Array(data.labels.length).fill(data.threshold),
                    yAxisID: 'humidity',
                    borderColor: crimson,
                    borderDash: [5, 5],
                    pointRadius: 0,
                    borderWidth: 1,
                },
            ],
        },
        options: {
            responsive: true,
            maintainAspectRatio: false,
            interaction: { intersect: false, mode: 'index' },
            plugins: {
                legend: { display: false },
                tooltip: {
                    backgroundColor: '#0f172a',
                    padding: 10,
                    titleFont: { family: 'Inter', size: 11 },
                    bodyFont: { family: 'Inter', size: 10 },
                },
            },
            scales: {
                x: {
                    grid: { display: false },
                    border: { display: false },
                    ticks: { color: muted, font: { family: 'Inter', size: 9 }, maxRotation: 0 },
                },
                humidity: {
                    type: 'linear',
                    position: 'left',
                    min: 20,
                    max: 100,
                    grid: { color: grid },
                    border: { display: false },
                    ticks: { color: muted, stepSize: 20, font: { family: 'Inter', size: 9 } },
                },
                temperature: {
                    type: 'linear',
                    position: 'right',
                    min: 15,
                    max: 35,
                    grid: { display: false },
                    border: { display: false },
                    ticks: { display: false },
                },
            },
        },
    });
}

document.querySelectorAll('[data-diagnosis-image]').forEach((container) => {
    const image = container.querySelector('img');
    const overlay = container.querySelector('canvas[data-detections]');
    if (!(image instanceof HTMLImageElement) || !(overlay instanceof HTMLCanvasElement)) return;

    let detections;
    try {
        detections = JSON.parse(overlay.dataset.detections ?? '[]');
    } catch {
        return;
    }
    const classLabels = {
        'angular leafspot': 'Bercak Daun Bersudut',
        'anthracnose fruit rot': 'Busuk Buah Antraknosa',
        'blossom blight': 'Hawar Bunga',
        'gray mold': 'Kapang Kelabu (Botrytis)',
        'leaf spot': 'Bercak Daun',
        'powdery mildew fruit': 'Embun Tepung pada Buah',
        'powdery mildew leaf': 'Embun Tepung pada Daun',
    };

    const render = () => {
        const bounds = container.getBoundingClientRect();
        const width = bounds.width;
        const height = bounds.height;
        const pixelRatio = window.devicePixelRatio || 1;
        overlay.width = Math.round(width * pixelRatio);
        overlay.height = Math.round(height * pixelRatio);
        const context = overlay.getContext('2d');
        if (!context) return;
        context.scale(pixelRatio, pixelRatio);
        context.clearRect(0, 0, width, height);
        if (!image.naturalWidth || !image.naturalHeight) return;

        const scale = Math.min(width / image.naturalWidth, height / image.naturalHeight);
        const imageWidth = image.naturalWidth * scale;
        const imageHeight = image.naturalHeight * scale;
        const offsetX = (width - imageWidth) / 2;
        const offsetY = (height - imageHeight) / 2;

        detections.forEach((detection) => {
            const box = detection?.box;
            const confidence = Number(detection?.confidence);
            if (
                typeof detection?.label !== 'string'
                || !Array.isArray(box)
                || box.length !== 4
                || !box.every((coordinate) => Number.isFinite(coordinate) && coordinate >= 0 && coordinate <= 1)
                || !Number.isFinite(confidence)
                || confidence < 0
                || confidence > 100
                || box[2] <= box[0]
                || box[3] <= box[1]
            ) return;

            const left = offsetX + box[0] * imageWidth;
            const top = offsetY + box[1] * imageHeight;
            const boxWidth = (box[2] - box[0]) * imageWidth;
            const boxHeight = (box[3] - box[1]) * imageHeight;
            const className = detection.label.trim().toLowerCase().replace(/[\s_]+/g, ' ');
            const label = `${classLabels[className] ?? detection.label} ${confidence.toFixed(1)}%`;
            context.strokeStyle = '#22c55e';
            context.lineWidth = 2;
            context.strokeRect(left, top, boxWidth, boxHeight);
            context.font = 'bold 12px sans-serif';
            const labelWidth = context.measureText(label).width + 10;
            const labelTop = Math.max(0, top - 22);
            context.fillStyle = '#166534';
            context.fillRect(left, labelTop, labelWidth, 20);
            context.fillStyle = '#ffffff';
            context.fillText(label, left + 5, labelTop + 14);
        });
    };

    image.addEventListener('load', render);
    const observer = new ResizeObserver(render);
    observer.observe(container);
    render();
});
