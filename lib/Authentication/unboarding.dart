import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'login.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  final PageController _pageController = PageController();
  int currentPage = 0;
  late AnimationController _animController;
  late Animation<Offset> _imageSlide;
  late Animation<Offset> _textSlide;
  late Animation<double> _fadeIn;

  final List<Map<String, String>> pages = [
    {
      "title": "Welcome to D-Ride – Your Journey, Your Way",
      "desc":
      "Experience hassle-free hauling and ride-sharing. D-Ride gets you where you need to go with ease.",
      "image": "assets/images/1.jpeg"
    },
    {
      "title": "Choose Your Ride – Tailored to Your Needs",
      "desc":
      "Pick your preferred vehicle — car, van, or truck — and book in seconds with just a few taps.",
      "image": "assets/images/2.jpeg"
    },
    {
      "title": "Secure Payments & Seamless Trips",
      "desc":
      "Pay safely with M-Ride Wallet, Mobile Money, or Cash. Fast, secure, and simple.",
      "image": "assets/images/3.jpeg"
    },
  ];

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _imageSlide =
        Tween<Offset>(begin: const Offset(0, 0.2), end: Offset.zero).animate(
          CurvedAnimation(parent: _animController, curve: Curves.easeOut),
        );

    _textSlide =
        Tween<Offset>(begin: const Offset(0, 0.4), end: Offset.zero).animate(
          CurvedAnimation(parent: _animController, curve: Curves.easeOut),
        );

    _fadeIn = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeIn,
    );

    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _animateNewPage(int index) {
    setState(() => currentPage = index);
    _animController.reset();
    _animController.forward();
  }

  void finishOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_seen', true);
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => LoginPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    const Color primaryGreen = Color(0xFF00C853);

    return Scaffold(
      backgroundColor: primaryGreen,
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: SafeArea(
          child: PageView.builder(
            controller: _pageController,
            onPageChanged: _animateNewPage,
            itemCount: pages.length,
            itemBuilder: (context, index) {
              final page = pages[index];
              return Column(
                children: [
                  // Top animated image
                  Expanded(
                    flex: 6,
                    child: SlideTransition(
                      position: _imageSlide,
                      child: FadeTransition(
                        opacity: _fadeIn,
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Image.asset(
                            page['image']!,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Bottom curved container
                  Expanded(
                    flex: 5,
                    child: Container(
                      width: double.infinity,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(40),
                          topRight: Radius.circular(40),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 24.0, vertical: 28.0),
                        child: SlideTransition(
                          position: _textSlide,
                          child: FadeTransition(
                            opacity: _fadeIn,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  children: [
                                    Text(
                                      page['title']!,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.black,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      page['desc']!,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 15,
                                        color: Colors.grey[700],
                                      ),
                                    ),
                                  ],
                                ),

                                // Indicator dots
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: List.generate(
                                    pages.length,
                                        (dotIndex) => AnimatedContainer(
                                      duration:
                                      const Duration(milliseconds: 300),
                                      margin: const EdgeInsets.symmetric(
                                          horizontal: 4.0),
                                      height: 8,
                                      width: currentPage == dotIndex ? 24 : 8,
                                      decoration: BoxDecoration(
                                        color: currentPage == dotIndex
                                            ? primaryGreen
                                            : Colors.grey[300],
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  ),
                                ),

                                // Buttons
                                if (index == pages.length - 1)
                                  SizedBox(
                                    width: double.infinity,
                                    child: ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: primaryGreen,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                          BorderRadius.circular(12.0),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 14),
                                      ),
                                      onPressed: finishOnboarding,
                                      child: const Text(
                                        "Let's Get Started",
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  )
                                else
                                  Row(
                                    mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                    children: [
                                      TextButton(
                                        onPressed: finishOnboarding,
                                        child: const Text(
                                          "Skip",
                                          style: TextStyle(
                                            fontSize: 16,
                                            color: Colors.grey,
                                          ),
                                        ),
                                      ),
                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: primaryGreen,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                            BorderRadius.circular(12.0),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 30, vertical: 12),
                                        ),
                                        onPressed: () => _pageController.nextPage(
                                            duration: const Duration(
                                                milliseconds: 500),
                                            curve: Curves.easeInOut),
                                        child: const Text(
                                          "Continue",
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
