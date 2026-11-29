document.addEventListener("DOMContentLoaded", function () {
	"use strict";

	/* =======================
  // Menu
  ======================= */
	var body = document.querySelector("body"),
		menuOpenIcon = document.querySelector(".nav__icon-menu"),
		menuCloseIcon = document.querySelector(".nav__icon-close"),
		menuList = document.querySelector(".main-nav");

	menuOpenIcon.addEventListener("click", () => {
		menuOpen();
	});

	menuCloseIcon.addEventListener("click", () => {
		menuClose();
	});

	function menuOpen() {
		menuList.classList.add("is-open");
	}

	function menuClose() {
		menuList.classList.remove("is-open");
	}

	/* =======================
  // Animation Load Page
  ======================= */
	setTimeout(function () {
		body.classList.add("is-in");
	}, 150);

	/* ==================================
  // Stop Animations After All Have Run
  ================================== */
	setTimeout(function () {
		body.classList.add("stop-animations");
	}, 1500);

	/* ======================================
  // Stop Animations During Window Resizing
  ====================================== */
	let resizeTimer;
	window.addEventListener("resize", () => {
		document.body.classList.add("resize-animation-stopper");
		clearTimeout(resizeTimer);
		resizeTimer = setTimeout(() => {
			document.body.classList.remove("resize-animation-stopper");
		}, 300);
	});

	/* ============================
  // Smooth scrolling to section
  ============================ */
	document.querySelectorAll(".works-button").forEach((anchor) => {
		anchor.addEventListener("click", function (e) {
			e.preventDefault();

			document.querySelector(this.getAttribute("href")).scrollIntoView({
				behavior: "smooth",
			});
		});
	});

	/* ============================
  // Scroll to top
  ============================ */
	const btnScrollToTop = document.querySelector(".top");

	window.addEventListener("scroll", function () {
		window.scrollY > window.innerHeight
			? btnScrollToTop.classList.add("is-active")
			: btnScrollToTop.classList.remove("is-active");
	});

	btnScrollToTop.addEventListener("click", function () {
		if (window.scrollY != 0) {
			window.scrollTo({
				top: 0,
				left: 0,
				behavior: "smooth",
			});
		}
	});
});
