let searchSetup = false;
let fuse;

async function initIndex() {
	if (searchSetup) return;

	const indexEl = document.getElementById("search-index");
	if (!indexEl) return;

	const url = indexEl.textContent.trim();
	const response = await fetch(url);

	if (!response.ok) throw new Error(`HTTP error! status: ${response.status}`);

	const options = {
		includeScore: false,
		includeMatches: true,
		ignoreLocation: true,
		threshold: 0.25,
		keys: [
			{ name: "title", weight: 3 },
			{ name: "description", weight: 2 },
			{ name: "body", weight: 1 }
		]
	};

	fuse = new Fuse(await response.json(), options);
	searchSetup = true;
}

function toggleSearch() {
	const searchBar = document.getElementById("search-bar");
	const searchContainer = document.getElementById("search-container");
	if (!searchBar || !searchContainer) return;

	const isActive = searchContainer.classList.toggle("active");

	if (isActive) {
		searchBar.removeAttribute("disabled");
		searchBar.focus();
		initIndex().catch((err) => console.error("Search init error:", err));
	} else {
		searchBar.setAttribute("disabled", "");
	}
}

function debounce(actual_fn, wait) {
	let timeoutId;
	return (...args) => {
		clearTimeout(timeoutId);
		timeoutId = setTimeout(() => {
			actual_fn(...args);
		}, wait);
	};
}

function initSearch() {
	const searchBar = document.getElementById("search-bar");
	const searchContainer = document.getElementById("search-container");
	const searchResults = document.getElementById("search-results");
	const searchToggle = document.getElementById("search-toggle");
	if (!searchBar || !searchContainer || !searchResults || !searchToggle) return;

	const MAX_ITEMS = 10;
	const MAX_RESULTS = 4;

	function makeTeaser(result, searchVal) {
		const TEASER_SIZE = 25;
		const resultDiv = document.createElement("div");
		resultDiv.className = "search-result item";

		const titleLink = document.createElement("a");
		titleLink.className = "result-title";
		titleLink.href = result.item.url;
		titleLink.textContent = result.item.title;
		resultDiv.appendChild(titleLink);

		if (!result.matches) return resultDiv;

		for (const match of result.matches) {
			if (match.key === "title") continue;

			const indices = [...match.indices]
				.sort((a, b) => Math.abs(a[1] - a[0] + 1 - searchVal.length) - Math.abs(b[1] - b[0] + 1 - searchVal.length))
				.slice(0, MAX_RESULTS);
			const value = match.value;

			for (const ind of indices) {
				const start = Math.max(0, ind[0] - TEASER_SIZE);
				const end = Math.min(value.length, ind[1] + 1 + TEASER_SIZE);

				const span = document.createElement("span");
				if (start > 0) span.appendChild(document.createTextNode("…"));
				span.appendChild(document.createTextNode(value.substring(start, ind[0])));

				const strong = document.createElement("strong");
				strong.textContent = value.substring(ind[0], ind[1] + 1);
				span.appendChild(strong);

				span.appendChild(document.createTextNode(value.substring(ind[1] + 1, end)));
				if (end < value.length) span.appendChild(document.createTextNode("…"));
				resultDiv.appendChild(span);
			}

			if (match.indices.length > MAX_RESULTS) {
				const moreSpan = document.createElement("span");
				moreSpan.className = "more-matches";
				const moreEl = document.getElementById("more-matches-text");
				const template = moreEl ? moreEl.textContent : "$MATCHES more matches";
				moreSpan.textContent = template.replace("$MATCHES", `+${match.indices.length - MAX_RESULTS}`);
				resultDiv.appendChild(moreSpan);
			}
		}
		return resultDiv;
	}

	const performSearch = debounce(() => {
		if (!fuse) return;

		const searchVal = searchBar.value.trim();
		if (!searchVal) {
			searchResults.innerHTML = "";
			searchResults.style.display = "none";
			return;
		}

		const results = fuse.search(searchVal, { limit: MAX_ITEMS });

		searchResults.innerHTML = "";
		for (const result of results) {
			searchResults.appendChild(makeTeaser(result, searchVal));
		}

		searchResults.style.display = results.length > 0 ? "flex" : "none";
	}, 250);

	searchBar.addEventListener("input", performSearch);

	document.addEventListener("click", function (event) {
		if (
			searchSetup &&
			searchContainer.classList.contains("active") &&
			!searchContainer.contains(event.target) &&
			!searchToggle.contains(event.target)
		) {
			toggleSearch();
		}
	});

	document.addEventListener("keydown", function (event) {
		const tag = document.activeElement.tagName;
		if (event.key === "/" && tag !== "INPUT" && tag !== "TEXTAREA") {
			event.preventDefault();
			if (!searchContainer.classList.contains("active")) {
				toggleSearch();
			}
		} else if (event.key === "Escape" && searchContainer.classList.contains("active")) {
			toggleSearch();
		}
	});

	searchToggle.addEventListener("click", toggleSearch);
}

if (document.readyState === "complete" || (document.readyState !== "loading" && !document.documentElement.doScroll)) {
	initSearch();
} else {
	document.addEventListener("DOMContentLoaded", initSearch);
}
